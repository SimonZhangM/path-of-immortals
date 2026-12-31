class_name QinglanDepartureQuest
extends RefCounted
## Main quest seven: node arrivals plus a persisted route checkpoint for the sect reunion.
const ID := "quest.prologue.qinglanchujie"
const PREFIX := "base.map_event.quest.qinglanchujie."
const ACCEPTED_FLAG := "base.story.qinglanchujie.accepted"
const GATE_CHAT := "base.dialogue.xieyunshu.chat.north_gate"
const GUARD_ASKED := "base.story.qinglanchujie.guard_asked"
const HERBS_REMEMBERED := "base.story.qinglanchujie.herbs_remembered"
const TOKEN_FLAG := "base.story.qinglanchujie.token_received"
const GATE_FLAG := "base.story.qinglanchujie.gate_permitted"
const NAME_FLAG := "base.story.xieyunshu.name_known"
const EXCELLENT_FACT := "base.story.qinglanchujie.trial_excellent"
const JOINED_FLAG := "base.story.qinglan.joined"
const IDENTITY_FLAG := "base.story.qinglanchujie.identity_received"
const RESIDENCE_FLAG := "base.story.qinglanchujie.residence_settled"
const SETTLEMENT_SCENES := ["registration", "residence", "letters"]
const COMPLETED_FLAG := "base.story.prologue.completed"
const TRAINING_SEEN := "base.story.qinglanchujie.training_introduced"
const ROAD_SCENES := ["road_departure", "road_signpost", "road_approach"]
const GARDEN_SCENES := ["garden_visit", "garden_landing", "garden_return"]
const Roster = preload("res://scripts/core/companion_roster.gd")
const ReturnVisit = preload("res://scripts/quests/qinglan_return_visit.gd")
const DIALOGUE_REVISION := 11
const TRIP_ID := "quest.main.toutanghuizhen"
const READY_FLAG := "base.story.qinglan.departure_ready"
const TRAIL_SCENES := ["fox_falls","fox_coast","fox_vine"]
const RETURN_SCENES := ["town_return","fox_basket"] + TRAIL_SCENES
const ALI_SCENES := ["return_plan","shrine_exit","river_lookback"]
const EMPTY_BAG_REMINDER := "base.story.qinglanchujie.empty_bag_reminder"
const SLOPE_REACHED := "base.story.qinglanchujie.slope_with_fox"
const Side = preload("res://scripts/quests/mountain_side_quests.gd")
const Reply = preload("res://scripts/quests/story_reply.gd")
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/qinglan_departure.json"))

static func initial() -> Dictionary:
	return {"active":"","line":0,"dialogue_revision":DIALOGUE_REVISION,"location":{},"route_resume":{},"visited_peaks":[],"reward_pending":false,"done":[],"token_received":false,"trial_needs_rest":false,"accepted_at":0,"updated_at":0,"accepted_location":""}

static func story(state: MapLoadoutState) -> Dictionary:
	return state.quests[ID]

static func accepted(state: MapLoadoutState) -> bool:
	return not story(state).accepted_location.is_empty()

static func available(state: MapLoadoutState) -> bool:
	return HomecomingQuest.completed(state) and int(state.growth.realm)>=1

static func battle_error() -> String:
	const POINT := "base.map.quyu.qinglanzong.point.n31"
	var location: Variant = data.get("locations", {}).get("trial_intro")
	if not location is Dictionary or location.get("point_id") != POINT or location.get("map_id") != POINT.get_slice(".point.", 0):
		return "剧情战斗地点无效。"
	return MapEventRegistry.story_battle_error(data.get("battle"), PREFIX + "battle", POINT, "base.enemy.shilianmukui", true)

static func configuration_error() -> String:
	var xp_error := QuestState.experience_error(data.rewards)
	if not xp_error.is_empty(): return xp_error
	var note: Dictionary = data.scenes.residence.book_note
	if note.lines.size()<2 or note.plain_page.strip_edges().is_empty(): return "居所翻书对白缺失。"
	for line: String in note.lines:
		if line.strip_edges().is_empty(): return "居所眉批不可为空。"
	var battle_issue := battle_error()
	if not battle_issue.is_empty(): return battle_issue
	if data.get("quest_id")!=ID: return "青岚初阶配置无效。"
	var checkpoint: Dictionary = data.get("town_pass",{})
	var token: Dictionary = checkpoint.get("reward",{})
	for key in ["mortal","ask","reply","again","herbs","later","empty","both","pharmacy","clinic","missing"]:
		if str(checkpoint.get("remarks",{}).get(key,"")).strip_edges().is_empty(): return "北门对白缺失。"
	for key in ["outpost_new","known","after_chat"]:
		if str(checkpoint.get("asked_openings",{}).get(key,"")).strip_edges().is_empty(): return "驻点问路对白缺失。"
	if token.get("quantity")!=1 or not str(token.get("item_id","")).begins_with("base.map_item.") or not str(token.get("id","")).begins_with("base.map_reward."): return "北门信牌配置无效。"
	if not str(checkpoint.get("north_route","")).begins_with(RiverQuest.TOWN+".route.") or not str(checkpoint.get("mountain_route","")).begins_with(data.locations.gate.map_id+".route."): return "北门通路配置无效。"
	var visit_error := ReturnVisit.configuration_error(data.return_visit,data.speakers)
	if not visit_error.is_empty(): return visit_error
	var issue := Reply.configuration_error(data.scenes.letters,data.speakers,["trial","desk"])
	if not issue.is_empty(): return issue
	var letters: Dictionary = data.scenes.letters
	if not letters.get("overnight_caption") is String or letters.overnight_caption.strip_edges().is_empty(): return "家书过夜提示缺失。"
	if letters.documents.get(str(letters.lines.size()-1),{}).get("layout")!="small": return "缺少序章结束页。"
	var recipients := []
	for key: String in letters.documents:
		var document: Dictionary = letters.documents[key]
		if not key.is_valid_int() or int(key)<=letters.choice_line or int(key)>=letters.lines.size(): return "家书显示位置无效。"
		if document.get("layout","")!="small": recipients.append(document.get("recipient",""))
	if recipients!=["mother","qinghe"]: return "家书收信人或顺序无效。"
	for key in ["tree","no_crossing","reported","no_message","news","thanks","crossing"]:
		if not letters.qinghe_variants.get(key) is String or letters.qinghe_variants[key].strip_edges().is_empty(): return "清禾家书缺少对应经历。"
	if data.scenes.mother.farewell_lines.keys()!=HomecomingQuest.data.scenes.guidance.replies.keys(): return "临行嘱托未对应求学心愿。"
	if data.clinic_revision_5_tail.size()!=12: return "医馆旧对白位置映射无效。"
	for line: Variant in data.clinic_revision_5_tail:
		if not WorldCalendar.integer_between(line,17,mini(data.scenes.clinic.lines.size(),data.scenes.clinic_outing.lines.size())-1): return "医馆旧对白位置映射无效。"
	var registration: Dictionary = data.scenes.registration
	var board: Variant = registration.get("completion_reward")
	if not board is Dictionary or board.get("id")!="base.map_reward.qinglanchujie.registration_board" or board.get("item_id")!="base.map_item.qinglan_board_2" or board.get("quantity")!=1:
		return "执事堂入门阵盘配置无效。"
	var line_map: Variant = registration.get("revision_4_line_map")
	if not line_map is Array or line_map.size()!=15: return "青岚初阶登记对白映射无效。"
	for index in line_map.size():
		if not WorldCalendar.integer_between(line_map[index],0,data.legacy_scenes.registration.lines.size()-1) or (index>0 and line_map[index]<=line_map[index-1]):
			return "青岚初阶登记对白映射无效。"
	var access: Dictionary = data.get("map_access",{})
	if access.get("map_id")!="base.map.quyu.qinglanzong" or access.get("starts_after")!="gate" or not access.get("stages") is Array or access.stages.size()!=3: return "青岚宗分阶段通路配置无效。"
	for i in access.stages.size():
		var stage: Dictionary = access.stages[i]
		if stage.get("until")!=["trial_battle","registration","residence"][i]: return "青岚宗通路开放顺序无效。"
		for key: String in ["points","routes","service_points"]:
			if not stage.get(key) is Array: return "青岚宗通路列表无效。"
			var seen := {}
			for id: Variant in stage[key]:
				if not id is String or not id.begins_with(access.map_id+(".route." if key=="routes" else ".point.")) or seen.has(id): return "青岚宗通路标识无效。"
				seen[id] = true
		for id: String in stage.service_points:
			if id not in stage.points: return "青岚宗服务节点不在开放通路内。"
	for row: Dictionary in data.first_return.values():
		var target: Dictionary = row.targets[0].duplicate()
		target.erase("story_target")
		if target.is_empty() or not MapLoadoutState.valid_map_location(target): return "返镇指引地点无效。"
	if not MapLoadoutState.valid_map_location(data.get("shrine_landing",{})): return "离祠落点无效。"
	var points: Variant = data.get("river_lookback_points")
	if not points is Array or points.is_empty(): return "河湾回头对白缺少触发点。"
	for point in points:
		if not MapLoadoutState.valid_map_location({"map_id":data.shrine_landing.map_id,"point_id":point}) or points.count(point)!=1:
			return "河湾回头对白触发点无效或重复。"
	for key in ["cavern_exit","cavern_landing"]:
		if not MapLoadoutState.valid_map_location(data.get(key,{})): return "灵渊出口或落点无效。"
	var upgrade: Dictionary = data.scenes.mother.get("storage_upgrade",{})
	if not WorldCalendar.integer_between(upgrade.get("after_line"),0,data.scenes.mother.lines.size()-2) or not ContentRegistry._positive_integer(upgrade.get("capacity")): return "母亲储物袋升级配置无效。"
	var notice: Dictionary = data.scenes.mother.get("notices",{}).get(str(int(upgrade.after_line)+1),{})
	if notice.get("layout")!="tiny" or not notice.get("text") is String or notice.text.is_empty(): return "母亲储物袋提示缺失。"
	var demo_notice: Variant = data.scenes.get("letters", {}).get("demo_notice")
	if demo_notice != null:
		if not demo_notice is Dictionary or demo_notice.get("layout") != "small": return "试玩版终点提示配置无效。"
		for key: String in ["title", "body", "button"]:
			if not demo_notice.get(key) is String or demo_notice[key].strip_edges().is_empty(): return "试玩版终点提示文案缺失。"
	if not MapLoadoutState.valid_map_location(data.get("trial_rest_location", {})): return "木傀考核休息地点无效。"
	var rules: Variant = data.get("trial_rules")
	if not rules is Dictionary or not WorldCalendar.integer_between(rules.get("excellent_seconds"), 1, 60): return "木傀考核优秀用时无效。"
	if not ContentRegistry._positive_integer(rules.get("training_reward")): return "木傀练功修为奖励无效。"
	if not ResourceLoader.exists(str(rules.get("training_background","")), "Texture2D"): return "木傀练功底图缺失。"
	var tail: Variant = rules.get("fox_intro_tail")
	if not tail is Dictionary or not tail.get("lines") is Array or not tail.get("line_speakers") is Array or tail.lines.is_empty() or tail.lines.size()!=tail.line_speakers.size(): return "木傀台下对白与说话人不匹配。"
	for i in tail.lines.size():
		if not tail.lines[i] is String or tail.lines[i].strip_edges().is_empty() or not data.speakers.has(tail.line_speakers[i]): return "木傀台下对白无效。"
	var human_tail: Dictionary = rules.get("human_intro_tail",{})
	if human_tail.get("lines",[]).size()!=tail.lines.size() or human_tail.get("line_speakers",[]).size()!=tail.lines.size(): return "阿璃在考核台下的对白数量不匹配。"
	for i in tail.lines.size():
		if not data.speakers.has(human_tail.line_speakers[i]) or human_tail.lines[i].is_empty(): return "阿璃在考核台下的对白无效。"
	for key: String in ["fox_passed_line", "human_passed_line", "excellent_line", "timeout_summary", "choice_line", "replay_choice_line", "replay_victory_summary", "replay_timeout_summary", "training_title"]:
		if not rules.get(key) is String or rules[key].strip_edges().is_empty(): return "木傀考核提示缺失。"
	var peak_ids := {}
	for peak: Dictionary in data.exploration.peaks:
		if peak_ids.has(peak.id) or not MapLoadoutState.valid_map_location({"map_id":peak.map_id,"point_id":peak.point_id}): return "七峰探索配置无效。"
		peak_ids[peak.id] = true
	for location: Dictionary in data.locations.values():
		if not MapLoadoutState.valid_map_location(location): return "青岚初阶地点无效。"
	for step: String in data.get("pending_locations",{}):
		if data.pending_locations[step]!="base.map.quyu.qinglanzong": return "青岚初阶待绑定区域无效。"
		if data.locations.has(step) and data.locations[step].map_id!=data.pending_locations[step]: return "青岚初阶待绑定地点区域不匹配。"
	for scene: Dictionary in data.scenes.values()+data.legacy_scenes.values():
		if scene.step!="river_lookback" and not data.locations.has(scene.step) and not data.get("pending_locations",{}).has(scene.step) and not data.get("route_triggers",{}).has(scene.step): return "青岚初阶对白缺少地点声明。"
		if scene.lines.is_empty() or scene.lines.size()!=scene.line_speakers.size(): return "青岚初阶对白与说话人不匹配。"
		var gender_error := DialogueJournal.female_lines_error(scene)
		if not gender_error.is_empty(): return gender_error
		var line_error := HomecomingQuest.prologue_lines_error(scene)
		if not line_error.is_empty(): return line_error
		if scene.has("reward"):
			var reward: Variant = scene.reward
			if not reward is Dictionary or not str(reward.get("id", "")).begins_with("base.map_reward.") or reward.get("item_id")!=MapGatheringRewards.SPIRIT_STONE_ID or not WorldCalendar.integer_between(reward.get("quantity"),1,10000): return "青岚初阶赠礼配置无效。"
			if not WorldCalendar.integer_between(scene.get("reward_after_line"),0,scene.lines.size()-2): return "青岚初阶赠礼时机无效。"
		if scene.has("revision_3_line_map"):
			if not scene.revision_3_line_map is Array or scene.revision_3_line_map.is_empty(): return "青岚初阶第三版对白映射无效。"
			var previous := -1
			for index: Variant in scene.revision_3_line_map:
				if not WorldCalendar.integer_between(index,0,scene.lines.size()-1) or index<previous: return "青岚初阶第三版对白映射无效。"
				previous = int(index)
		if scene.has("legacy_line_map"):
			if not scene.legacy_line_map is Array or scene.legacy_line_map.is_empty(): return "青岚初阶旧对白位置映射无效。"
			var previous := -1
			var target_count: int = scene.get("revision_3_line_map",scene.lines).size()
			for index: Variant in scene.legacy_line_map:
				if not WorldCalendar.integer_between(index,0,target_count-1) or index<previous: return "青岚初阶旧对白位置映射无效。"
				previous = int(index)
		for i in scene.lines.size():
			if scene.lines[i].is_empty() or not data.speakers.has(scene.line_speakers[i]): return "青岚初阶对白无效。"
	for step: String in data.get("route_triggers",{}):
		var trigger: Dictionary = data.route_triggers[step]
		if step!="reunion" or trigger.get("map_id")!="base.map.quyu.qinglanzong": return "青岚初阶途中触发区域无效。"
		if not str(trigger.get("route_id","")).begins_with(trigger.map_id+".route."): return "青岚初阶途中路线无效。"
		for key: String in ["from_point","to_point"]:
			if not MapLoadoutState.valid_map_location({"map_id":trigger.map_id,"point_id":trigger.get(key,"")}): return "青岚初阶途中端点无效。"
		if trigger.from_point==trigger.to_point or not (trigger.get("progress") is float or trigger.get("progress") is int) or trigger.progress<=0 or trigger.progress>=1: return "青岚初阶途中位置无效。"
	return ""

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if not WorldCalendar.integer_between(raw.get("dialogue_revision",0),0,DIALOGUE_REVISION): return false
	if not WorldCalendar.integer_between(raw.get("line"),0,1000): return false
	if int(raw.get("dialogue_revision",0))<6 and raw.get("active","") in ["clinic","clinic_outing"] and raw.line>=29: return false
	if int(raw.get("dialogue_revision",0))<2 and raw.get("active","")=="mother" and int(raw.line)>17: return false
	if int(raw.get("dialogue_revision",0))==2 and raw.get("active","")=="mother" and int(raw.line)>23: return false
	# Save validation runs before normalization; validate the migrated position
	# too, otherwise old tail-line saves would be rejected before they can load.
	if int(raw.get("dialogue_revision",0)) < 5:
		if raw.get("active","")=="registration" and raw.line>=15: return false
		if raw.get("active","")=="clinic_outing" and raw.line>=27: return false
	raw = _migrate_dialogue(raw)
	for key in ["active","accepted_location"]:
		if not raw.get(key) is String: return false
	for key in ["accepted_at","updated_at"]:
		if not WorldCalendar.integer_between(raw.get(key),0,WorldCalendar.MAX_DAY): return false
	if not raw.get("location") is Dictionary or not raw.get("done") is Array or not raw.get("token_received") is bool or not raw.get("reward_pending") is bool: return false
	if raw.has("legacy_dialogue") and (not raw.legacy_dialogue is bool or not raw.legacy_dialogue or not data.legacy_scenes.has(raw.active)): return false
	if raw.has("trial_with_ali") and (not raw.get("trial_with_fox",false) or raw.trial_with_ali!=true): return false
	if raw.has("trial_with_fox") and (raw.active!="trial_intro" or not raw.trial_with_fox is bool or not raw.trial_with_fox): return false
	if raw.has("book_note_mode") and (raw.active!="residence" or raw.has("legacy_dialogue") or raw.book_note_mode not in ["pending","plain","guided"]): return false
	if raw.has("book_invited") and (not raw.book_invited is bool or not raw.book_invited or "residence" not in raw.done): return false
	var dawn_pending: bool = raw.active=="letters" and raw.reward_pending
	if dawn_pending and not raw.has("letters_day"): return false
	if raw.has("letters_day") and (("letters" not in raw.done and not dawn_pending) or not WorldCalendar.integer_between(raw.letters_day,0,raw.updated_at)): return false
	if raw.has("message_entrusted") and (not raw.message_entrusted is bool or not raw.message_entrusted or "registration" not in raw.done): return false
	if raw.active=="letters" and not raw.has("legacy_dialogue"):
		if not Reply.valid_cursor(data.scenes.letters,int(raw.line),raw.get("letter_topic","")): return false
	elif raw.has("letter_topic"):
		if "letters" not in raw.done or not raw.letter_topic is String or not data.scenes.letters.replies.has(raw.letter_topic): return false
	if dawn_pending:
		if raw.line!=_entry("letters",raw).lines.size()-1: return false
	elif raw.reward_pending:
		var pending_entry: Dictionary = data.scenes.get(raw.get("active",""),{})
		if raw.active!="mother" or not pending_entry.has("reward") or raw.line!=pending_entry.reward_after_line: return false
	var visited: Variant = raw.get("visited_peaks",[])
	if not visited is Array: return false
	var peak_ids: Array = data.exploration.peaks.map(func(peak: Dictionary): return peak.id)
	var visited_seen := {}
	for id: Variant in visited:
		if id not in peak_ids or visited_seen.has(id): return false
		visited_seen[id] = true
	if not raw.get("trial_needs_rest", false) is bool: return false
	if raw.get("trial_needs_rest", false) and ("trial_intro" not in raw.done or "trial_battle" in raw.done): return false
	var resume: Variant = raw.get("route_resume",{})
	if not resume is Dictionary: return false
	if not resume.is_empty() and (raw.active!="reunion" or not valid_route_resume(resume)): return false
	if not WorldCalendar.integer_between(raw.get("line"),0,1000): return false
	var seen := {}
	for step: Variant in raw.done:
		if step not in ["mother","return_plan","shrine_exit","river_lookback","pharmacy","clinic","outpost","town_guard","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed"]+RETURN_SCENES+ROAD_SCENES+GARDEN_SCENES+SETTLEMENT_SCENES or seen.has(step): return false
		seen[step] = true
	if raw.accepted_location not in ["",data.accepted_location,data.legacy_mother_location,data.legacy_garden_location]: return false
	# Legacy saves counted three edges. Preserve interrupted dialogue even at
	# a former third stop, but do not start a new scene by the old count.
	if raw.has("river_steps"):
		if raw.has("river_lookback_pending") or not WorldCalendar.integer_between(raw.river_steps,0,3): return false
		if raw.active=="river_lookback" and raw.river_steps!=3: return false
	if raw.has("river_lookback_pending") and (not raw.river_lookback_pending is bool or not raw.river_lookback_pending): return false
	if raw.has("river_steps") or raw.has("river_lookback_pending"):
		if "shrine_exit" not in raw.done or "river_lookback" in raw.done: return false
	elif raw.active=="river_lookback": return false
	if raw.accepted_location.is_empty():
		# The prelude shares the dialogue cursor and gift receipt, not acceptance.
		if raw.has("deferred_garden") or raw.accepted_at!=0 or raw.token_received or not visited.is_empty(): return false
		for step: String in raw.done:
			if step not in ["mother"]+RETURN_SCENES+ALI_SCENES: return false
		if raw.active not in ["","mother","fox_falls_known"]+RETURN_SCENES+ALI_SCENES: return false
		if raw.done.is_empty() and raw.active.is_empty():
			return raw.line==0 and raw.location.is_empty() and raw.updated_at==0
	if raw.has("return_visit") and (raw.accepted_location.is_empty() or not ReturnVisit.valid(raw.active,raw.return_visit)): return false
	if "river_lookback" in raw.done and "shrine_exit" not in raw.done: return false
	if not raw.done.is_empty() and "mother" not in raw.done: return false
	if raw.token_received!=("outpost" in raw.done): return false
	if ("town_guard" in raw.done or raw.active=="town_guard") and not farewells_done(raw): return false
	for step: String in ROAD_SCENES:
		if (step in raw.done or raw.active==step) and not farewells_done(raw): return false
	if raw.active in ROAD_SCENES and "mountain_gate" in raw.done: return false
	if ("mountain_gate" in raw.done or "gate" in raw.done) and not farewells_done(raw): return false
	if "gate" in raw.done and "mountain_gate" not in raw.done: return false
	if (raw.active=="reunion" or "reunion" in raw.done) and "gate" not in raw.done: return false
	if raw.active=="gate" and "mountain_gate" not in raw.done: return false
	if (raw.active.begins_with("root_test_") or "root_test" in raw.done) and "reunion" not in raw.done: return false
	if (raw.active=="trial_intro" or "trial_intro" in raw.done) and "root_test" not in raw.done: return false
	if raw.active=="trial_retry" and ("trial_intro" not in raw.done or "trial_battle" in raw.done): return false
	if "trial_battle" in raw.done and "trial_intro" not in raw.done: return false
	if (raw.active=="trial_passed" or "trial_passed" in raw.done) and "trial_battle" not in raw.done: return false
	if (raw.active=="registration" or "registration" in raw.done) and "trial_passed" not in raw.done: return false
	if (raw.active=="residence" or "residence" in raw.done) and "registration" not in raw.done: return false
	if (raw.active=="letters" or "letters" in raw.done) and ("residence" not in raw.done or visited.size()!=data.exploration.peaks.size()): return false
	for index in GARDEN_SCENES.size():
		var step: String = GARDEN_SCENES[index]
		if (raw.active==step or step in raw.done) and ("gate" not in raw.done or index>0 and GARDEN_SCENES[index-1] not in raw.done): return false
	if raw.has("deferred_garden"):
		var old: Variant = raw.deferred_garden
		if not old is Dictionary or not old.get("scene") is String or old.scene not in GARDEN_SCENES or "gate" not in raw.done: return false
		var key: String = old.scene
		var ix := GARDEN_SCENES.find(key)
		if key in raw.done or raw.active in GARDEN_SCENES or (ix>0 and GARDEN_SCENES[ix-1] not in raw.done): return false
		if not WorldCalendar.integer_between(old.get("line",-1),0,data.scenes[key].lines.size()-1): return false
	if raw.active.is_empty(): return raw.line==0 and raw.location.is_empty() and "mother" in raw.done
	if not data.scenes.has(raw.active): return false
	var entry: Dictionary = _entry(raw.active,raw)
	if raw.line>=entry.lines.size() or entry.step in raw.done: return false
	if data.get("route_triggers",{}).has(entry.step):
		if resume.is_empty() or raw.location!={"map_id":data.route_triggers[entry.step].map_id,"point_id":resume.from}: return false
	elif entry.step=="shrine_exit":
		if raw.location not in [data.locations.shrine_exit,data.cavern_exit]: return false
	elif entry.step=="river_lookback":
		if raw.location.get("map_id")!=data.shrine_landing.map_id or not MapLoadoutState.valid_map_location(raw.location): return false
	elif not data.locations.has(entry.step): return false
	elif raw.location!=data.locations[entry.step]:
		if entry.step!="residence" or raw.location!=data.legacy_locations.residence: return false
	return entry.step=="mother" or "mother" in raw.done

# Old saves credited this chapter at the meal. Leave actual town farewells intact.
static func legacy_prelude(raw: Dictionary) -> bool:
	if int(raw.get("dialogue_revision",0))<11 and raw.get("accepted_location")==data.legacy_garden_location:
		if raw.get("active") not in [""]+ALI_SCENES+RETURN_SCENES or not raw.get("done") is Array: return false
		return raw.done.all(func(key): return key in ["mother"]+ALI_SCENES+RETURN_SCENES)
	if int(raw.get("dialogue_revision",0))>=9 or raw.get("accepted_location")!=data.legacy_mother_location: return false
	if raw.get("active") not in ["","mother","fox_falls_known"]+RETURN_SCENES or not raw.get("done") is Array: return false
	for step: Variant in raw.done:
		if step not in ["mother"]+RETURN_SCENES: return false
	return true

static func _migrate_dialogue(raw: Dictionary) -> Dictionary:
	var result := raw.duplicate(true)
	if int(result.get("dialogue_revision",0))<1:
		var entry: Dictionary = data.scenes.get(result.get("active",""),{})
		var mapping: Array = entry.get("legacy_line_map",[])
		var index := int(result.get("line",0))
		if index>=0 and index<mapping.size(): result.line = int(mapping[index])
	# An unfinished older farewell resumes with the new gift before leaving.
	# Completed scenes stay completed and never receive a retroactive payment.
	if int(result.get("dialogue_revision",0))<2 and result.get("active","")=="mother" and int(result.get("line",0)) in [15,16,17]:
		result.line = 15
	if int(result.get("dialogue_revision",0))<3 and result.get("active","")=="mother" and int(result.get("line",0)) in [21,22,23]:
		result.line = 21
	if int(result.get("dialogue_revision",0))<4:
		var entry: Dictionary = data.scenes.get(result.get("active",""),{})
		var mapping: Array = entry.get("revision_3_line_map",[])
		var index := int(result.get("line",0))
		if index>=0 and index<mapping.size(): result.line = int(mapping[index])
	if int(result.get("dialogue_revision",0)) < 5 and result.get("active","")=="registration":
		var old_index := int(result.get("line",-1))
		if old_index >= 0 and old_index < 15:
			result.line = data.scenes.registration.revision_4_line_map[old_index]
	if int(result.get("dialogue_revision",0))<6:
		var scene: String = result.get("active","") if result.get("active","") is String else ""
		var cursor := int(result.get("line",0))
		if data.legacy_scenes.has(scene):
			# Finish the interrupted conversation verbatim, then retire this marker.
			result.legacy_dialogue = true
		elif scene in ["clinic","clinic_outing"] and cursor>=17 and cursor<29:
			# The old hesitation made no mention of books. Introduce them before
			# asking which ones she chose, or resume at the corresponding later topic.
			result.line = data.clinic_revision_5_tail[cursor-17]
	# Older legacy_scenes keep their own lines. Only the v6 live script gained
	# one line between the identity token and the residence instructions.
	if int(result.get("dialogue_revision",0))==6 and result.get("active","")=="registration" and not result.get("legacy_dialogue",false) and result.line>=4:
		result.line = int(result.line)+1
	# Six lines were inserted after the promise to say goodbye. Keep the receipt,
	# the bag upgrade and its tiny notice at their original points in the story.
	if int(result.get("dialogue_revision",0))<8 and result.get("active","")=="mother" and int(result.line)>10:
		result.line = int(result.line)+6
	# Saves which have already travelled up the mountain do not need to backtrack.
	if int(result.get("dialogue_revision",0))<10 and result.get("token_received",false) and result.get("done") is Array and "town_guard" not in result.done:
		if "mountain_gate" in result.done or result.get("active","") in ROAD_SCENES or result.done.any(func(key): return key in ROAD_SCENES):
			result.done.append("town_guard")
	if legacy_prelude(result):
		result.accepted_location = ""
		result.accepted_at = 0
	result.dialogue_revision = DIALOGUE_REVISION
	return result

static func storage_bag_capacity(quests: Dictionary) -> int:
	var saved := normalized(quests.get(ID,initial()))
	var upgrade: Dictionary = data.scenes.mother.storage_upgrade
	if "mother" in saved.done or (saved.active=="mother" and int(saved.line)>int(upgrade.after_line)):
		return int(upgrade.capacity)
	return 0

static func normalized(raw: Dictionary) -> Dictionary:
	var result := _migrate_dialogue(raw)
	# Old exits could start counting before the first garden visit. Keep a
	# dialogue already on screen, but do not carry an early exit past the garden.
	if result.erase("river_steps") and (result.active=="river_lookback" or "return_plan" in result.done):
		result.river_lookback_pending = true
	# Set aside an interrupted legacy visit until the residence step is complete.
	if result.active in GARDEN_SCENES and "residence" not in result.done:
		result.deferred_garden={"scene":result.active,"line":result.line}
		result.active=""
		result.line=0
		result.location={}
	# Preserve the read position, but resume at the new home without moving the player.
	if result.active=="residence" and result.location==data.legacy_locations.residence:
		result.location = data.locations.residence.duplicate(true)
	if not result.has("route_resume"): result.route_resume = {}
	if not result.has("trial_needs_rest"): result.trial_needs_rest = false
	if not result.has("visited_peaks"): result.visited_peaks = []
	# Older saves allowed a return without recording the one-off garden tour.
	# Preserve that completed trip when its only access route is retired.
	if int(raw.get("dialogue_revision",0))<5 and "garden_return" in result.done and "baicaofeng" not in result.visited_peaks:
		result.visited_peaks.append("baicaofeng")
	for key in ["line","accepted_at","updated_at","dialogue_revision"]: result[key] = int(result[key])
	if result.has("letters_day"): result.letters_day = int(result.letters_day)
	return result

static func farewells_done(saved: Dictionary) -> bool:
	for step: String in ["mother","pharmacy","clinic","outpost"]:
		if step not in saved.done: return false
	return true

static func friends_farewells_done(saved: Dictionary) -> bool:
	return "pharmacy" in saved.done and "clinic" in saved.done

# Continue the meal in the same save, keeping the existing gift receipt and bag cursor.
static func start_mother(state: MapLoadoutState) -> void:
	var saved := story(state)
	if accepted(state) or "mother" in saved.done: return
	saved.active = "mother"
	saved.location = data.locations.mother.duplicate()
	saved.updated_at = WorldCalendar.current_day(state.calendar)

static func visited_slope_with_fox(state: MapLoadoutState) -> bool:
	return Side.completed(state,Side.FOX) and (state.narrative.flags.get(SLOPE_REACHED,false) or "fox_falls" in story(state).done)

# Check the carried ingredients when the first conversation opens, never consume them.
static func ready_to_say_goodbye(state: MapLoadoutState) -> bool:
	return visited_slope_with_fox(state) and ReturnVisit.has_herb(state)

static func _accept_in_town(state: MapLoadoutState) -> void:
	var saved := story(state)
	saved.accepted_at = WorldCalendar.current_day(state.calendar)
	saved.accepted_location = data.accepted_location
	DialogueConditions.apply_flags(state.narrative,[ACCEPTED_FLAG,READY_FLAG])
	state.quest_tracking = {"ids":[ID],"shown":true}

static func awaiting_plan(state: MapLoadoutState) -> bool:
	return Side.completed(state,Side.BRIDGE) and "return_plan" not in story(state).done

# Both exits lead back to populated roads. The first departure owns the dialogue,
# regardless of whether the player went to the garden or the sect first.
static func awaiting_exit(state: MapLoadoutState) -> bool:
	return Roster.human(state.narrative) and "shrine_exit" not in story(state).done

static func shrine_trip(state: MapLoadoutState, exit: Dictionary) -> bool:
	if not awaiting_exit(state) or state.map_location.get("point_id")!=exit.get("point_id"): return false
	if state.map_location==data.cavern_exit: return exit.get("target_point")==data.cavern_landing.point_id
	return state.map_location==data.locations.shrine_exit and exit.get("target_point")==data.shrine_landing.point_id

static func crossing_shrine(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return saved.active=="shrine_exit" and saved.line==data.scenes.shrine_exit.lines.size()-1

# Called only on the staged river or mountain arrival. A failed transfer leaves the last line retryable.
static func land_from_shrine(state: MapLoadoutState) -> String:
	var saved := story(state)
	var landing: Dictionary = data.cavern_landing if saved.location==data.cavern_exit else data.shrine_landing
	if not crossing_shrine(state) or state.map_location!=landing: return "阿璃变回狐形时的转场落点无效。"
	saved.done.append("shrine_exit")
	if landing==data.shrine_landing and Side.completed(state,Side.BRIDGE):
		saved.river_lookback_pending = true
	saved.active = ""
	saved.location = {}
	saved.line = 0
	DialogueConditions.apply_facts(state.narrative,[Roster.TRAVEL_AS_FOX,"base.story.qinglanchujie.shrine_exit_done"])
	return ""

static func lookback_due(state: MapLoadoutState, map_id: String, point_id: String) -> bool:
	if map_id!=data.shrine_landing.map_id or point_id not in data.river_lookback_points: return false
	var saved := story(state)
	# Also applies to the retained map after battle and a save made on the cliff.
	return saved.get("river_lookback_pending",false) and Side.completed(state,Side.BRIDGE) and MapEventRegistry.story_allowed(state,point_id)

static func before_transformation(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return "mother" in saved.done and not Roster.transformed(state.narrative)

static func _return_scene(state: MapLoadoutState, location: Dictionary) -> String:
	var saved := story(state)
	if location==data.locations.town_return and "town_return" not in saved.done and state.map_previous_location.is_empty() and Side.story(state,Side.FOX).accepted_location.is_empty():
		return "town_return"
	if not Side.completed(state,Side.FOX) or Roster.transformed(state.narrative): return ""
	if state.map_previous_location.is_empty():
		for key: String in ["fox_coast","fox_vine"]:
			if key not in saved.done and location==data.locations[key]: return key
	if location==data.locations.fox_basket and "fox_basket" not in saved.done and "fox_falls" not in saved.done:
		return "fox_basket"
	if location==data.locations.fox_falls and "fox_basket" in saved.done and "fox_falls" not in saved.done and OldLampQuest.story(state).active.is_empty():
		return "fox_falls_known" if OldLampQuest.accepted(state) else "fox_falls"
	return ""

static func first_return_step(state: MapLoadoutState) -> String:
	var saved := story(state)
	if not Side.completed(state,Side.FOX): return "board"
	if "fox_basket" not in saved.done and "fox_falls" not in saved.done: return "basket"
	return "slope"

static func entered_region(state: MapLoadoutState, map_id: String) -> void:
	# Returning to the private story locations must allow the unfinished human scenes.
	var saved := story(state)
	if "shrine_exit" in saved.done and Roster.transformed(state.narrative):
		if map_id in [Side.Ali.MAP,Side.Ali.SHRINE] and "return_plan" not in saved.done:
			state.narrative.flags.erase(Roster.TRAVEL_AS_FOX)
		elif state.map_location in [data.shrine_landing,data.cavern_landing] and Roster.human(state.narrative):
			DialogueConditions.apply_facts(state.narrative,[Roster.TRAVEL_AS_FOX])
		if state.map_location==data.shrine_landing and Side.completed(state,Side.BRIDGE) and "river_lookback" not in saved.done:
			saved.river_lookback_pending = true
	if map_id!=data.locations.fox_falls.map_id or state.narrative.flags.get(SLOPE_REACHED,false): return
	if not Side.completed(state,Side.FOX): return
	DialogueConditions.apply_facts(state.narrative,[SLOPE_REACHED])
	if TRIP_ID in state.quest_tracking.ids: state.quest_tracking.ids.erase(TRIP_ID)
	state.revision += 1

static func show_trip(state: MapLoadoutState) -> bool:
	var saved := story(state)
	if "mother" not in saved.done or accepted(state): return false
	if Side.completed(state,Side.FOX):
		return not visited_slope_with_fox(state) and state.map_location.get("map_id","")!=data.locations.fox_falls.map_id
	return not Side.accepted(state,Side.FOX)

static func has_town_token(state: MapLoadoutState) -> bool:
	var reward: Dictionary = data.town_pass.reward
	var saved := story(state)
	return saved.token_received and "outpost" in saved.done and accepted(state) \
		and MapLoadoutState.receipt_matches(state.granted_rewards.get(reward.id),reward) \
		and state.storage.quantities_by_item().get(reward.item_id,0)>0

static func can_present_token(state: MapLoadoutState) -> bool:
	return int(state.growth.realm)>=1 and farewells_done(story(state)) and has_town_token(state)

static func town_cleared(state: MapLoadoutState) -> bool:
	return "town_guard" in story(state).done and can_present_token(state)

# Allow a direct visit on return from the slope. Unless the player asks at the gate,
# keep the two farewells as the first suggestions on the map and in the journal.
static func show_outpost(state: MapLoadoutState) -> bool:
	return friends_farewells_done(story(state)) or state.narrative.flags.get(GUARD_ASKED,false)

static func town_remark(state: MapLoadoutState, point: String) -> Dictionary:
	if point not in [data.locations.outpost.point_id,data.locations.town_guard.point_id,data.locations.pharmacy.point_id]: return {}
	var saved := story(state)
	if not saved.active.is_empty(): return {}
	var flags: Dictionary = state.narrative.flags
	var text: Dictionary = data.town_pass.remarks
	const PLAYER := "base.map_player.chen_yu"
	const NARRATOR := "base.narrator"
	var key := ""
	var actor := PLAYER
	var facts := []
	if point==data.locations.pharmacy.point_id:
		if accepted(state) or not visited_slope_with_fox(state) or flags.get(EMPTY_BAG_REMINDER,false) or ReturnVisit.has_herb(state): return {}
		key = "empty"
		facts = [EMPTY_BAG_REMINDER]
	elif point==data.locations.outpost.point_id:
		if int(state.growth.realm)<1 or accepted(state) or saved.token_received or ready_to_say_goodbye(state): return {}
		if not flags.get(GUARD_ASKED,false) or flags.get(HERBS_REMEMBERED,false): return {}
		if Side.xie_away(state): return {}
		key = "later" if visited_slope_with_fox(state) else "herbs"
		facts = [HERBS_REMEMBERED]
	elif point==data.locations.town_guard.point_id:
		if int(state.growth.realm)<1:
			key = "mortal"
			actor = NARRATOR
		elif not saved.token_received:
			if not flags.get(GUARD_ASKED,false):
				return {"id":"base.map_event.town.guard_denied","lines":[text.ask,text.reply],
					"line_speakers":[PLAYER,NARRATOR],"story_flags_on_complete":[GUARD_ASKED]}
			key = "again"
			actor = NARRATOR
		elif not has_town_token(state): key = "missing"
		elif not friends_farewells_done(saved):
			key = "clinic" if "pharmacy" in saved.done else ("pharmacy" if "clinic" in saved.done else "both")
	if key.is_empty(): return {}
	return {"id":"base.map_event.town."+key,"lines":[text[key]],"line_speakers":[actor],"story_flags_on_complete":facts}

static func north_exit_error(state: MapLoadoutState, point_id: String) -> String:
	if point_id not in [data.town_pass.exit,data.locations.gate.point_id]: return ""
	if int(state.growth.realm)<1: return data.town_pass.mortal_hint
	if not story(state).token_received: return data.town_pass.ask_hint
	if not friends_farewells_done(story(state)): return data.town_pass.farewell_hint
	if not town_cleared(state): return data.town_pass.locked_hint
	if point_id==data.locations.gate.point_id and "gate" not in story(state).done: return "请先向值守弟子出示信牌，等候通报。"
	return ""

# Older builds recorded only the handover. Upgrade that receipt once, never
# recreate a missing physical item from a current-version flag.
static func recover_old_token(raw: Dictionary, owned: Dictionary, grants: Dictionary) -> String:
	if int(raw.get("dialogue_revision",0))>=10 or not raw.get("token_received",false) or "outpost" not in raw.get("done",[]): return ""
	var reward: Dictionary = data.town_pass.reward
	if grants.has(reward.id): return ""
	if owned.find_key(reward.item_id)==null:
		var unit_id := "reward.%s.0" % reward.id
		if owned.has(unit_id): return "沈砚舟的信牌物品编号已被占用。"
		owned[unit_id] = reward.item_id
	grants[reward.id] = {"item_id":reward.item_id,"quantity":1}
	return ""

static func is_gate(map_id: String, point_id: String) -> bool:
	return map_id==data.locations.gate.map_id and point_id==data.locations.gate.point_id

static func gate_exit_hint(state: MapLoadoutState, map_id: String, point_id: String) -> String:
	if map_id!=RiverQuest.TOWN and not is_gate(map_id,point_id): return ""
	return north_exit_error(state,point_id)

static func arrival(state: MapLoadoutState, map_id: String, point_id: String) -> String:
	var location := {"map_id":map_id,"point_id":point_id}
	var saved := story(state)
	if not saved.active.is_empty(): return saved.active if saved.location==location else ""
	if lookback_due(state,map_id,point_id): return "river_lookback"
	# Independent one-shot observations at the user-selected route nodes.
	# Older saves can continue from their current position without retracing the road.
	if "mountain_gate" not in saved.done and "town_guard" in saved.done:
		for step: String in ROAD_SCENES:
			if location==data.locations[step] and step not in saved.done and has_town_token(state): return step
	if is_gate(map_id,point_id) and town_cleared(state) and "gate" not in saved.done: return "gate"
	if data.locations.has("reunion") and location==data.locations.reunion and "gate" in saved.done and "reunion" not in saved.done: return "reunion"
	if location==data.locations.root_test and "reunion" in saved.done and "root_test" not in saved.done:
		var count: int = state.growth.roots.size()
		return "root_test_"+(str(count) if count>=1 and count<=5 else "other")
	if location==data.locations.trial_intro and "root_test" in saved.done and "trial_intro" not in saved.done: return "trial_intro"
	if location==data.locations.trial_intro and "trial_battle" in saved.done and "trial_passed" not in saved.done: return "trial_passed"
	if location==data.locations.registration and "trial_passed" in saved.done and "registration" not in saved.done: return "registration"
	if location==data.locations.residence and "registration" in saved.done and "residence" not in saved.done: return "residence"
	if location==data.locations.letters and all_peaks_visited(state) and "letters" not in saved.done: return "letters"
	if "residence" in saved.done and saved.has("deferred_garden"):
		var waiting: String = saved.deferred_garden.scene
		if waiting != "garden_return" and location==data.locations[waiting]: return waiting
	# Only a committed N27 -> N26 crossing may start the thank-you scene.
	if "residence" in saved.done and "gate" in saved.done:
		for index in range(GARDEN_SCENES.size()-1):
			var step: String = GARDEN_SCENES[index]
			if location==data.locations[step] and step not in saved.done and (index==0 or GARDEN_SCENES[index-1] in saved.done): return step
	if not available(state): return ""
	if "mother" not in saved.done: return "mother" if location==data.locations.mother else ""
	if before_transformation(state):
		var trail := _return_scene(state,location)
		if not trail.is_empty(): return trail
	if location==data.locations.return_plan and awaiting_plan(state): return "return_plan"
	if map_id!=RiverQuest.TOWN: return ""
	if not accepted(state):
		if point_id not in [data.locations.pharmacy.point_id,data.locations.clinic.point_id,data.locations.outpost.point_id]: return ""
		if not ready_to_say_goodbye(state): return ""
	if location==data.locations.town_guard and "town_guard" not in saved.done and can_present_token(state): return "town_guard"
	for step: String in ["pharmacy","clinic","outpost"]:
		if location==data.locations[step] and step not in saved.done:
			if step=="clinic": return "clinic_outing"
			if step=="outpost":
				if MountainSideQuests.xie_away(state): return ""
				if state.narrative.flags.get("base.story.xieyunshu.rescue_discussed",false): return "outpost_after_outing"
				return "outpost_known" if state.narrative.flags.get(NAME_FLAG,false) else "outpost_new"
			return step
	return ""

static func interaction(state: MapLoadoutState, map_id: String, point_id: String) -> String:
	return arrival(state,map_id,point_id)

static func apply_membership(narrative: Dictionary, done: Array) -> void:
	# Rebuild from completed steps, never from a referral or the current day.
	if "registration" in done:
		DialogueConditions.apply_flags(narrative,[JOINED_FLAG,IDENTITY_FLAG])
	if "residence" in done:
		DialogueConditions.apply_flags(narrative,[RESIDENCE_FLAG])
	if "letters" in done:
		DialogueConditions.apply_flags(narrative,[COMPLETED_FLAG,"base.story.qinglanchujie.letters_ready"])

static func registration_reward() -> Dictionary:
	return data.scenes.registration.completion_reward

# The same receipt covers new registrations and pre-reward chapter saves.
# The ownership ledger includes warehoused and currently equipped boards.
static func ensure_registration_board(owned: Dictionary, grants: Dictionary) -> String:
	var reward := registration_reward()
	if grants.has(reward.id):
		return "" if MapLoadoutState.receipt_matches(grants[reward.id],reward) else "执事堂入门阵盘领取记录不符。"
	if owned.find_key(reward.item_id)==null:
		var unit_id := "reward.%s.0" % reward.id
		if owned.has(unit_id): return "执事堂入门阵盘的物品编号已被占用。"
		owned[unit_id] = reward.item_id
	grants[reward.id] = {"item_id":reward.item_id,"quantity":reward.quantity}
	return ""

static func sync_membership_flags(state: MapLoadoutState) -> void:
	var saved := story(state)
	apply_membership(state.narrative,saved.done)
	# Conversation facts do not refresh unrelated NPCs' regular visits.
	# Older registrations and letters did not record a promise or a choice.
	if saved.get("message_entrusted",false):
		DialogueConditions.apply_facts(state.narrative,["base.story.qinglanchujie.message_entrusted"])
	if "baicaofeng" in saved.get("visited_peaks",[]):
		DialogueConditions.apply_facts(state.narrative,["base.story.qinglanchujie.baicaofeng_visited"])
	if "letters" in saved.done and saved.has("letter_topic"):
		DialogueConditions.apply_facts(state.narrative,["base.story.qinglanchujie.letter_"+saved.letter_topic])

static func access_stage(state: MapLoadoutState, map_id: String) -> Dictionary:
	var access: Dictionary = data.map_access
	var done: Array = story(state).done
	if map_id!=access.map_id or access.starts_after not in done: return {}
	for stage: Dictionary in access.stages:
		if stage.until not in done: return stage
	return {}

static func service_allowed(state: MapLoadoutState, point_id: String) -> bool:
	if not point_id.begins_with(str(data.map_access.map_id)+".point."): return true
	var stage := access_stage(state,data.map_access.map_id)
	return stage.is_empty() or point_id in stage.service_points

static func point_allowed(state: MapLoadoutState, map_id: String, point_id: String) -> bool:
	var stage := access_stage(state,map_id)
	return stage.is_empty() or point_id in stage.points

static func access_gates(state: MapLoadoutState, map_id: String, graph: Dictionary, current_point: String) -> Dictionary:
	var gates := MapTravelState.access_gates(access_stage(state,map_id),graph,current_point)
	# R02 is the sole way past the town guard. R18 would otherwise let the fox
	# excursion bypass him from the coastal landing. Keep R41 and R19 open.
	if map_id==RiverQuest.TOWN and not town_cleared(state):
		# A save already outside the gate may walk back to the guard.
		gates.routes[data.town_pass.north_route] = data.locations.town_guard.point_id
	if map_id==data.locations.fox_vine.map_id and not town_cleared(state):
		gates.routes[data.town_pass.mountain_route] = true
	return gates

static func all_peaks_visited(state: MapLoadoutState) -> bool:
	return "residence" in story(state).done and story(state).get("visited_peaks",[]).size()==data.exploration.peaks.size()

static func record_peak_visit(state: MapLoadoutState, path: String, event_id: String) -> String:
	var saved := story(state)
	if not accepted(state) or "letters" in saved.done or not saved.active.is_empty(): return ""
	for peak: Dictionary in data.exploration.peaks:
		if peak.event_id!=event_id: continue
		if state.map_location!={"map_id":peak.map_id,"point_id":peak.point_id}: return "当前地点不能记录这座山峰。"
		if peak.id in saved.visited_peaks: return ""
		if not point_allowed(state,peak.map_id,peak.point_id) or not service_allowed(state,peak.point_id):
			return "当前还不能游览这座山峰。"
		# Validate the updated visit and rebuild tracking before replacing the working file.
		var snapshot := state.snapshot()
		snapshot.quests[ID].visited_peaks.append(peak.id)
		snapshot.quests[ID].updated_at = WorldCalendar.current_day(state.calendar)
		var prepared := MapLoadoutStore.candidate_from_snapshot(state,snapshot)
		if not prepared.error.is_empty(): return prepared.error
		return _commit(state,prepared.state,path,"qinglan_peak_visit")
	return ""

static func peak_viewed(state: MapLoadoutState, event_id: String) -> bool:
	for peak: Dictionary in data.exploration.peaks:
		if peak.event_id==event_id: return peak.id in story(state).visited_peaks
	return false

static func battle_ready(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return saved.active.is_empty() and "trial_intro" in saved.done and "trial_battle" not in saved.done and state.map_location==data.locations.trial_intro

static func trial_replay_ready(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return saved.active.is_empty() and "trial_passed" in saved.done and state.map_location==data.locations.trial_intro

static func training_ready(state: MapLoadoutState) -> bool:
	return trial_replay_ready(state) and "letters" in story(state).done

static func introduce_training(state: MapLoadoutState, path: String) -> String:
	if state.narrative.flags.get(TRAINING_SEEN,false): return ""
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	DialogueConditions.apply_facts(next.narrative,[TRAINING_SEEN])
	var error := MapLoadoutStore.save(next,path)
	return state.restore(next.snapshot()) if error.is_empty() else error

static func training_reward(result: String, hp: float, max_hp: float) -> int:
	var full := int(data.trial_rules.training_reward)
	if result=="victory": return full
	if result!="retreat" or max_hp<=0: return 0
	var tiers := floori(clampf((max_hp-hp)*10.0/max_hp,0.0,10.0))
	return floori(full*tiers/10.0)

static func can_start_trial(state: MapLoadoutState) -> bool:
	return battle_ready(state) or trial_replay_ready(state)

static func record_victory(state: MapLoadoutState, event_id: String, elapsed_usec: int = -1) -> void:
	# Called only by the authoritative victory settlement before its atomic save.
	if event_id!=PREFIX+"battle" or not battle_ready(state) or not battle_error().is_empty(): return
	if elapsed_usec > 60_000_000: return
	story(state).done.append("trial_battle")
	story(state).trial_needs_rest = false
	story(state).updated_at = WorldCalendar.current_day(state.calendar)
	DialogueConditions.apply_facts(state.narrative,["base.story.qinglanchujie.trial_battle_done"])
	if elapsed_usec >= 0 and elapsed_usec <= int(data.trial_rules.excellent_seconds) * 1_000_000:
		DialogueConditions.apply_facts(state.narrative,[EXCELLENT_FACT])

static func record_timeout(state: MapLoadoutState, event_id: String) -> void:
	# Prepared on the return-save candidate; publication follows atomic save.
	if event_id!=data.battle.id or not battle_ready(state): return
	var saved := story(state)
	saved.active = "trial_retry"
	saved.trial_needs_rest = true
	saved.line = 0
	saved.location = state.map_location.duplicate(true)
	saved.updated_at = WorldCalendar.current_day(state.calendar)

static func needs_trial_rest(state: MapLoadoutState) -> bool:
	return bool(story(state).get("trial_needs_rest", false)) and "trial_battle" not in story(state).done

static func record_rest(state: MapLoadoutState, event: Dictionary) -> void:
	# Invoked only on a successful rest transaction's candidate, before save.
	# Opening/cancelling a panel or simply reaching the node never counts.
	if not needs_trial_rest(state) or state.map_location!=data.trial_rest_location: return
	if event.get("point_id", "")!=data.trial_rest_location.point_id: return
	story(state).trial_needs_rest = false
	story(state).updated_at = WorldCalendar.current_day(state.calendar)

static func garden_in_progress(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return "residence" in saved.done and "garden_visit" in saved.done and ("garden_return" not in saved.done or "baicaofeng" not in saved.visited_peaks)

static func can_finish_crossing(state: MapLoadoutState, map_id: String, edge: Dictionary) -> bool:
	var saved := story(state)
	return (
		"residence" in saved.done and saved.active.is_empty()
		and "garden_landing" in saved.done and "garden_return" not in saved.done
		and "baicaofeng" in saved.visited_peaks
		and map_id==data.locations.garden_return.map_id and state.map_location==data.locations.garden_landing
		and edge.get("from")==data.locations.garden_landing.point_id
		and edge.get("to")==data.locations.garden_return.point_id
	)

static func garden_route_closed(state: MapLoadoutState, map_id: String) -> bool:
	if map_id!=data.locations.garden_visit.map_id: return false
	# A legacy save already on the far bank retains an outward journey.
	if state.map_location.get("point_id", "")==data.locations.garden_landing.point_id: return false
	return not garden_in_progress(state)

static func garden_route_hidden(state: MapLoadoutState, map_id: String) -> bool:
	return "garden_return" in story(state).done and garden_route_closed(state,map_id)

static func route_available(state: MapLoadoutState, map_id: String) -> bool:
	var trigger: Dictionary = data.get("route_triggers",{}).get("reunion",{})
	var saved := story(state)
	return not trigger.is_empty() and map_id==trigger.map_id and accepted(state) and saved.active.is_empty() and "gate" in saved.done and "reunion" not in saved.done

static func valid_route_resume(resume: Dictionary) -> bool:
	var trigger: Dictionary = data.get("route_triggers",{}).get("reunion",{})
	return _resume_matches(resume,trigger) or _resume_matches(resume,data.get("legacy_route_triggers",{}).get("reunion",{}))

static func _resume_matches(resume: Dictionary, trigger: Dictionary) -> bool:
	if trigger.is_empty() or not resume.has_all(["route_id","from","to","progress","destination","pending_destination"]): return false
	if resume.route_id!=trigger.route_id or not (resume.progress is float or resume.progress is int) or not is_finite(float(resume.progress)) or not is_equal_approx(float(resume.progress),float(trigger.progress)): return false
	if [resume.from,resume.to] not in [[trigger.from_point,trigger.to_point],[trigger.to_point,trigger.from_point]]: return false
	for key: String in ["destination","pending_destination"]:
		if key=="pending_destination" and resume[key]=="": continue
		if not MapLoadoutState.valid_map_location({"map_id":trigger.map_id,"point_id":resume[key]}): return false
	return true

static func current_route_resume(resume: Dictionary) -> Dictionary:
	var result := resume.duplicate(true)
	var legacy: Dictionary = data.get("legacy_route_triggers",{}).get("reunion",{})
	if not _resume_matches(resume,legacy): return result
	var trigger: Dictionary = data.route_triggers.reunion
	result.from = trigger.from_point if resume.from==legacy.from_point else trigger.to_point
	result.to = trigger.to_point if resume.to==legacy.to_point else trigger.from_point
	result.progress = trigger.progress
	return result

static func clamp_route_resume(state: MapLoadoutState, resume: Dictionary, graph: Dictionary) -> Dictionary:
	var trip := current_route_resume(resume)
	var trigger: Dictionary = data.get("route_triggers",{}).get("reunion",{})
	if trigger.is_empty(): return trip
	var stage := access_stage(state,trigger.map_id)
	# Use the stage graph, not the one-way escape granted at an old loaded point.
	var allowed := {}
	var queue: Array = [trip.to]
	allowed[trip.to] = true
	while not queue.is_empty():
		var current: String = queue.pop_front()
		for edge: Dictionary in graph.get(current,[]):
			if not stage.is_empty() and (edge.id not in stage.routes or edge.to not in stage.points): continue
			if allowed.has(edge.to): continue
			allowed[edge.to]=true
			queue.append(edge.to)
	if not allowed.has(trip.destination): trip.destination=trip.to
	if not allowed.has(trip.pending_destination) or trip.pending_destination==trip.destination: trip.pending_destination=""
	return trip

static func restore_reunion_trip(state: MapLoadoutState, path: String, graph: Dictionary) -> String:
	var saved := story(state)
	if saved.active!="reunion": return ""
	var raw: Dictionary = saved.route_resume
	if not valid_route_resume(raw) or saved.location!=state.map_location: return "重逢存档的途中位置不一致。"
	var trip := clamp_route_resume(state,raw,graph)
	if raw==trip: return ""
	var snap:=state.snapshot()
	var origin: Dictionary = saved.location.duplicate()
	origin.point_id=trip.from
	snap.quests[ID].route_resume=trip
	snap.quests[ID].location=origin.duplicate()
	snap.map_location=origin.duplicate()
	if raw.from!=trip.from: snap.erase("map_previous_location")
	var candidate:=MapLoadoutStore.candidate_from_snapshot(state,snap)
	if not candidate.error.is_empty(): return candidate.error
	if not path.is_empty():
		var error:=MapLoadoutStore.save(candidate.state,path)
		if not error.is_empty(): return error
	return state.restore(candidate.state.snapshot())

static func marker_points(state: MapLoadoutState, map_id: String) -> Array[String]:
	var points: Array[String] = []
	for step: String in data.locations:
		if step in GARDEN_SCENES or step in RETURN_SCENES: continue
		if step in ALI_SCENES: continue
		if step=="outpost" and not show_outpost(state): continue
		var location: Dictionary = data.locations[step]
		if needs_trial_rest(state) and location==data.locations.trial_intro: continue
		if location.map_id==map_id and not arrival(state,map_id,location.point_id).is_empty() and location.point_id not in points: points.append(location.point_id)
	if map_id==data.locations.trial_intro.map_id and "trial_intro" in story(state).done and "trial_battle" not in story(state).done:
		var target: String = data.trial_rest_location.point_id if needs_trial_rest(state) else data.locations.trial_intro.point_id
		if target not in points: points.append(target)
	if "residence" in story(state).done and not all_peaks_visited(state):
		for peak: Dictionary in data.exploration.peaks:
			if peak.map_id==map_id and peak.id not in story(state).visited_peaks: points.append(peak.point_id)
	return points

static func has_guide_book(state: MapLoadoutState) -> bool:
	var book: Dictionary = RiverQuest.data.scenes.gift_book.reward
	if MapLoadoutState.receipt_matches(state.granted_rewards.get(book.id),book): return true
	return not RiverQuest.story(state).parcels.has("gift_book") and book.item_id in state.carried_owned().values()

static func _book_note_mode(state: MapLoadoutState) -> String:
	if not has_guide_book(state): return "pending"
	var home := HomecomingQuest.story(state)
	return "guided" if home.get("guidance_completed",false) and home.has("motive") else "plain"

static func _entry(scene: String, saved: Dictionary) -> Dictionary:
	if saved.get("active","")==scene and saved.get("legacy_dialogue",false): return data.legacy_scenes[scene]
	if saved.get("active","")==scene and saved.has("return_visit"):
		return ReturnVisit.compose(data.scenes[scene],data.return_visit,saved.return_visit)
	# Freeze the variant when the conversation begins, including across reloads.
	if scene=="trial_intro" and saved.get("trial_with_fox",false):
		var intro: Dictionary = data.scenes.trial_intro.duplicate(true)
		for field in ["lines","line_speakers"]:
			intro[field].pop_back()
			intro[field].append_array(data.trial_rules.human_intro_tail[field] if saved.get("trial_with_ali",false) else data.trial_rules.fox_intro_tail[field])
		return intro
	# Only new arrivals have a mode. Old in-progress conversations keep their last line.
	if scene=="residence" and saved.has("book_note_mode"):
		var room: Dictionary = data.scenes.residence.duplicate(true)
		if saved.book_note_mode=="pending":
			for index: String in room.pending_book_lines:
				room.lines[int(index)] = room.pending_book_lines[index]
		else:
			var note: Dictionary = room.book_note
			if saved.book_note_mode=="plain": note.lines[1] = note.plain_page
			room.lines.pop_back()
			room.lines.append_array(note.lines)
			for i in note.lines.size()-1: room.line_speakers.append(room.line_speakers.back())
		return room
	if scene!="letters": return data.scenes[scene]
	var entry: Dictionary = data.scenes.letters.duplicate(true)
	Reply.insert_reply(entry,saved.get("letter_topic",""))
	return entry

static func _write_letters(entry: Dictionary, saved: Dictionary, state: MapLoadoutState) -> void:
	var topic: String = saved.get("letter_topic","")
	var notes: Dictionary = entry.qinghe_variants
	var news: String = notes.news
	var journey: String = notes.no_crossing
	if state!=null:
		var parcel := MountainSideQuests.story(state,MountainSideQuests.PARCEL)
		if topic=="trial" and "meet" in parcel.done:
			entry.lines[int(entry.choice_line)+entry.replies.trial.lines.size()] = entry.replies.trial.met_mingchuan
		var together: bool = "tree" in MountainSideQuests.story(state,MountainSideQuests.QINGHE).done
		if "garden_return" in saved.done: journey = notes.tree if together else notes.crossing
		var visits: Array = state.narrative.npcs.get("base.npc.suqinghe",{}).get("done",[])
		if "base.dialogue.suqinghe.story.return" in visits or (together and state.narrative.flags.get(MountainSideQuests.QINGHE_MET,false)):
			news = notes.reported
	var thanks: String = notes.thanks if saved.get("message_entrusted",false) else notes.no_message
	for page: Dictionary in entry.documents.values():
		match page.get("recipient",""):
			"mother":
				if topic=="desk": page.body = entry.desk_body
			"qinghe":
				page.body = page.body.format({"news":news,"thanks":thanks,"journey":journey})

static func event(scene: String, state: MapLoadoutState = null) -> Dictionary:
	var saved := story(state) if state!=null else {}
	var result: Dictionary = _entry(scene,saved).duplicate(true)
	if scene=="letters" and result.has("replies"): _write_letters(result,saved,state)
	result.merge({"id":PREFIX+scene,"type":"dialogue","speaker_id":"base.map_player.chen_yu","presentation":data.presentation.duplicate(true),"speakers":data.speakers.duplicate(true)})
	if state!=null:
		HomecomingQuest.apply_prologue_lines(result,state)
		if result.step=="outpost" and state.narrative.flags.get(GUARD_ASKED,false):
			var opening: Dictionary = data.town_pass.asked_openings
			if scene=="outpost_new": result.lines[1] = opening.outpost_new
			elif GATE_CHAT in state.narrative.npcs.get("base.npc.xieyunshu",{}).get("done",[]): result.lines[0] = opening.after_chat
			else: result.lines[0] = opening.known
		if scene=="return_plan" and "shrine_exit" in saved.done:
			for index: String in result.already_talked:
				result.lines[int(index)] = result.already_talked[index]
				result.female_lines.erase(index)
		if scene=="shrine_exit":
			if "return_plan" not in saved.done: result.female_lines["4"] = result.early_female
			if saved.location==data.cavern_exit:
				for index: String in result.cavern_lines: result.lines[int(index)] = result.cavern_lines[index]
				result.female_lines["1"] = result.cavern_female
				result.erase("illustration")
		if scene=="mother":
			var motive: String = HomecomingQuest.story(state).get("motive","")
			result.lines[9] = result.farewell_lines.get(motive,result.lines[9])
			var index := int(result.storage_upgrade.after_line)+1
			var capacity := str(maxi(state.bag_capacity,int(result.storage_upgrade.capacity)))
			result.lines[index] = result.lines[index].replace("{capacity}",capacity)
			var notice: Dictionary = result.notices[str(index)]
			notice.text = notice.text.replace("{capacity}",capacity)
		if scene=="trial_passed":
			if state.narrative.flags.get(EXCELLENT_FACT, false): result.lines[1] = data.trial_rules.excellent_line
			if Roster.human(state.narrative): result.lines[2] = data.trial_rules.human_passed_line
			elif Roster.joined(state.narrative,Roster.FOX): result.lines[2] = data.trial_rules.fox_passed_line
		if scene=="letters" and result.has("after_spring") and "vision" in MountainSideQuests.Ali.saved(state).done:
			result.lines[-2] = result.after_spring
		var realm: String = state.registry.get_cultivation(CultivationGrowth.rank_id(state.growth)).name
		var cultivation := realm+WorldCalendar.chinese_number(int(state.growth.layer))+"层"
		var names: Array[String] = []
		var elements: Array[String] = []
		var labels := {"metal":"金","wood":"木","water":"水","fire":"火","earth":"土","wind":"风","thunder":"雷"}
		for element: String in labels:
			if element in state.growth.roots:
				names.append(labels[element])
				elements.append(element)
		for i in result.lines.size(): result.lines[i] = result.lines[i].replace("{player.cultivation}",cultivation).replace("{实际属性列表}","、".join(names))
		if result.get("illustration",{}).has("root_display"):
			result.illustration.root_display.elements = elements
			result.illustration.root_display.caption = "、".join(names)+"灵根"
	return result

static func reward_record(state: MapLoadoutState) -> Dictionary:
	var reward: Dictionary = data.scenes[story(state).active].reward
	var record := MapGatheringRewards.record_for(state.records,reward.item_id).duplicate(true)
	record.quantity = reward.quantity
	return record

static func demo_version() -> String:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/start_menu.json"))
	if parsed is Dictionary:
		var version := str(parsed.get("version", "")).strip_edges()
		if not version.is_empty():
			return version
	return "试玩版"

static func demo_notice_page() -> Dictionary:
	var raw: Variant = data.scenes.get("letters", {}).get("demo_notice")
	if not raw is Dictionary or raw.is_empty():
		return {}
	var page: Dictionary = raw.duplicate(true)
	var version := demo_version()
	page.title = str(page.get("title", "")).replace("{version}", version)
	page.body = str(page.get("body", "")).replace("{version}", version)
	return page

static func _finish_scene(next: MapLoadoutState, saved: Dictionary, entry: Dictionary) -> void:
	if entry.step!="trial_retry": saved.done.append(entry.step)
	if entry.step=="fox_coast":
		DialogueConditions.apply_facts(next.narrative,["base.story.ali.coast_hug"])
	# Only these versions actually say “下回带来”. Don't infer it on load.
	if entry.step=="residence" and saved.get("book_note_mode","") in ["plain","guided"]:
		saved.book_invited = true
	if entry.step=="letters":
		# Only the letter actually written can mention the sleeve. A later
		# trip to the garden cannot change what Qinghe read.
		if saved.has("letter_topic") and "garden_return" in saved.done:
			DialogueConditions.apply_facts(next.narrative,["base.story.qinglanchujie.letter_sleeve"])
	if entry.step=="registration":
		if not saved.has("legacy_dialogue"): saved.message_entrusted = true
		# Only the real transition records a date, on the transaction candidate.
		# Loading an older completed chapter must not invent this history.
		if not next.narrative.has("milestone_days"): next.narrative.milestone_days = {}
		next.narrative.milestone_days[JOINED_FLAG] = WorldCalendar.current_day(next.calendar)
	if entry.step=="gate": DialogueConditions.apply_flags(next.narrative,[GATE_FLAG])
	if entry.step=="mother": next.quest_tracking = {"ids":[TRIP_ID],"shown":true}
	if saved.active=="fox_falls": DialogueConditions.apply_facts(next.narrative,[OldLampQuest.FOX_OPENED])
	if entry.step=="outpost":
		saved.token_received = true
		DialogueConditions.apply_flags(next.narrative,[TOKEN_FLAG])
	DialogueConditions.apply_facts(next.narrative,["base.story.qinglanchujie."+entry.step+"_done"])
	if entry.step=="river_lookback": saved.erase("river_lookback_pending")
	saved.erase("return_visit")
	saved.erase("legacy_dialogue")
	saved.erase("book_note_mode")
	saved.erase("trial_with_fox")
	saved.erase("trial_with_ali")
	saved.active = ""
	saved.line = 0
	saved.location = {}
	saved.route_resume = {}

static func command(state: MapLoadoutState, path: String, action: String, scene := "", route_resume: Dictionary = {}) -> String:
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	var saved := story(next)
	match action:
		"garden_crossed":
			if not can_finish_crossing(next,data.locations.garden_return.map_id,route_resume): return "此次返岸尚不能结项。"
			next.set_map_location(data.locations.garden_return.map_id,data.locations.garden_return.point_id)
			saved.active="garden_return"
			saved.location=next.map_location.duplicate()
			if saved.get("deferred_garden",{}).get("scene","")=="garden_return":
				saved.line = int(saved.deferred_garden.line)
				saved.erase("deferred_garden")
		"leave_shrine":
			if not saved.active.is_empty() or not shrine_trip(next,route_resume) or not Roster.human(next.narrative):
				return "现在还不能离开。"
			saved.active = "shrine_exit"
			saved.location = next.map_location.duplicate()
		"begin_route":
			if scene!="reunion" or not valid_route_resume(route_resume) or not route_available(next,next.map_location.get("map_id","")) or next.map_location.get("point_id","")!=route_resume.from: return "当前路线或进度不能开始这段对白。"
			saved.active = scene
			saved.location = next.map_location.duplicate(true)
			saved.route_resume = route_resume.duplicate(true)
			next.quest_tracking.ids = [ID]
			next.quest_tracking.shown = true
		"begin":
			if not saved.active.is_empty(): return "" if saved.active==scene else "请先完成当前对白。"
			if next.map_location.is_empty() or scene.is_empty() or arrival(next,next.map_location.map_id,next.map_location.point_id)!=scene: return "当前地点或进度不能开始这段对白。"
			saved.active = scene
			saved.location = next.map_location.duplicate(true)
			if saved.get("deferred_garden",{}).get("scene","")==scene:
				saved.line=int(saved.deferred_garden.line)
				saved.erase("deferred_garden")
			# Gate arrival is separate from the three independently recorded road observations.
			if scene=="gate" and "mountain_gate" not in saved.done: saved.done.append("mountain_gate")
			if scene=="trial_intro" and Roster.joined(next.narrative,Roster.FOX):
				saved.trial_with_fox = true
				if Roster.human(next.narrative): saved.trial_with_ali = true
			if scene=="residence": saved.book_note_mode = _book_note_mode(next)
			if scene=="mother": start_mother(next)
			if data.scenes[scene].step in ["pharmacy","clinic","outpost"] and not accepted(next):
				_accept_in_town(next)
			if scene in ReturnVisit.SCENES and Roster.joined(next.narrative,Roster.FOX) and not Roster.human(next.narrative):
				saved.return_visit = {}
				if scene=="pharmacy": saved.return_visit = ReturnVisit.pharmacy_visit(next,data.return_visit.herb_priority)
				if scene=="road_departure": saved.return_visit.book = has_guide_book(next)
			if scene not in ALI_SCENES and data.scenes[scene].step not in TRAIL_SCENES:
				next.quest_tracking.ids = [ID if accepted(next) else TRIP_ID]
				next.quest_tracking.shown = true
		"choose":
			if saved.active!="letters" or saved.has("legacy_dialogue") or saved.location!=next.map_location: return "当前无需落笔。"
			var issue := Reply.choose(saved,data.scenes.letters,"letter_topic",scene)
			if not issue.is_empty(): return issue
		"advance":
			if saved.active.is_empty() or saved.reward_pending: return ""
			if crossing_shrine(next): return "请从祠门返回青石河湾。"
			if saved.active=="town_guard" and not can_present_token(next): return "请先带上沈砚舟的信牌。"
			var entry := _entry(saved.active,saved)
			if saved.line==entry.get("choice_line",-1): return "请先选好写给娘的话。"
			DialogueConditions.apply_facts(next.narrative,entry.get("facts_after",{}).get(str(saved.line),[]))
			if entry.has("reward") and saved.line==entry.reward_after_line and not next.has_reward(entry.reward.id): saved.reward_pending = true
			elif saved.line+1<entry.lines.size(): saved.line += 1
			elif saved.active=="letters":
				saved.letters_day = WorldCalendar.current_day(next.calendar)
				saved.reward_pending = true
			else:
				_finish_scene(next,saved,entry)
		"accept" when saved.active=="letters":
			if not saved.reward_pending: return ""
			CultivationGrowth.award_experience(next.growth,QuestState.completion_experience(data.rewards))
			saved.reward_pending = false
			_finish_scene(next,saved,_entry("letters",saved))
		"accept":
			if not saved.reward_pending: return ""
			var reward: Dictionary = data.scenes[saved.active].reward
			if not next.has_reward(reward.id) and not next.can_credit_stones(int(reward.quantity)): return "灵石数额超出存档可记录的范围。"
			var reward_error := next.add_reward(reward)
			if not reward_error.is_empty(): return reward_error
			# add_reward restores its candidate snapshot; reacquire the saved cursor.
			saved = story(next)
			saved.reward_pending = false
			saved.line += 1
		_: return "未知青岚初阶指令。"
	# Optional conversations share the cursor, but do not redate the main quest.
	var spoken: String = story(state).active if not story(state).active.is_empty() else saved.active
	if spoken not in ALI_SCENES and spoken not in TRAIL_SCENES and spoken!="fox_falls_known":
		story(next).updated_at = WorldCalendar.current_day(next.calendar)
	next.bag_capacity = maxi(next.bag_capacity,storage_bag_capacity(next.quests))
	sync_membership_flags(next)
	if saved.token_received and not story(state).token_received:
		var token: Dictionary = data.town_pass.reward
		if next.has_reward(token.id) or next.storage.quantities_by_item().has(token.item_id): return "沈砚舟的信牌已领取。"
		var issue := next.add_reward(token)
		if not issue.is_empty(): return issue
		if not MapLoadoutState.receipt_matches(next.granted_rewards.get(token.id),token) or next.storage.quantities_by_item().get(token.item_id,0)!=1: return "沈砚舟的信牌未能入袋。"
		saved = story(next)
	# One registration can consume two revisions. Reject the whole candidate before writing.
	if not DialogueJournal.valid_record(next.narrative): return "剧情记录无效或修订次数超限，原记录保留。"
	if "registration" in saved.done and "registration" not in story(state).done:
		# Commit the board with membership and its date, never on opening the hall.
		var registered := next.snapshot()
		if not registered.has("granted_rewards"): registered.granted_rewards = {}
		var issue := ensure_registration_board(registered.owned_units, registered.granted_rewards)
		if not issue.is_empty(): return issue
		issue = next.restore(registered,true)
		if not issue.is_empty(): return issue
	next.quest_tracking = QuestTracking.normalized(next.quest_tracking,QuestTracking.entries(next))
	# The letters were written the previous night, even if their reward is claimed at dawn.
	var chronicle_calendar := next.calendar
	if spoken=="letters" and action=="accept":
		chronicle_calendar = next.calendar.duplicate()
		chronicle_calendar.elapsed_days = saved.letters_day - chronicle_calendar.start_day
	preload("res://scripts/quests/growth_chronicles.gd").record_new(state.quests, state.narrative, next.quests, next.narrative, chronicle_calendar)
	# Save dawn together with the pending offer. Reloading or claiming cannot spend another day.
	if saved.active=="letters" and saved.reward_pending and not story(state).reward_pending:
		var day_error := next.advance_days(1,PREFIX+"letters")
		if not day_error.is_empty(): return day_error
	return _commit(state,next,path,"qinglan_departure")

static func _commit(state: MapLoadoutState, next: MapLoadoutState, path: String, reason: String) -> String:
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	# A changed listener can already have edited the live state.
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(next,path,reason)
	return error

# The temporary route card ends at the slope.
# It never grants rewards or creates an accepted Qinglan record.
static func trip_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var step := first_return_step(state)
	result.id = TRIP_ID
	result.title = data.first_return_title
	result.accepted_at = story(state).updated_at
	result.updated_at = story(state).updated_at
	result.accepted_location = data.legacy_mother_location
	match step:
		"board": result.stage_id = "first_return"
		"basket","slope": result.stage_id = "first_slope"
	result.summary = result.introductions[result.stage_id]
	var task: Dictionary = data.first_return[step].duplicate(true)
	result.people = []
	result.rewards = []
	result.objectives = [task]
	result.has_locked_next = false
	result.location = QuestTracking.location_card(task.targets[0].map_id)
	return result

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var saved := story(state)
	result.merge(saved,true)
	if "mother" not in saved.done: result.stage_id = "mother"
	elif "letters" in saved.done: result.stage_id = "completed"
	elif saved.active=="letters": result.stage_id = "letters"
	elif all_peaks_visited(state): result.stage_id = "homeward"
	elif "residence" in saved.done: result.stage_id = "settled"
	elif "registration" in saved.done: result.stage_id = "registered"
	elif "trial_battle" in saved.done: result.stage_id = "trial_cleared"
	elif needs_trial_rest(state): result.stage_id = "trial_rest"
	elif "trial_intro" in saved.done: result.stage_id = "trial_preparation"
	elif "root_test" in saved.done: result.stage_id = "root_test_done"
	elif "reunion" in saved.done: result.stage_id = "reunion_done"
	elif "gate" in saved.done: result.stage_id = "gate_passed"
	elif "mountain_gate" in saved.done: result.stage_id = "gate"
	elif farewells_done(saved): result.stage_id = "road" if "town_guard" in saved.done else "check_token"
	elif saved.token_received: result.stage_id = "farewells_token"
	elif friends_farewells_done(saved): result.stage_id = "outpost"
	else: result.stage_id = "farewells"
	result.objectives = data.objectives.duplicate(true)
	for row: Dictionary in result.objectives:
		row.completed = row.id in saved.done
		if row.id=="town_guard" and "mountain_gate" in saved.done: row.completed = true
		if row.id=="explore_peaks":
			row.current = saved.visited_peaks.size()
			row.required = data.exploration.peaks.size()
			row.completed = all_peaks_visited(state)
			row.targets = []
			for peak: Dictionary in data.exploration.peaks:
				var target := {"map_id":peak.map_id,"point_id":peak.point_id,"world_location_id":peak.world_location_id}
				if peak.id not in saved.visited_peaks: row.targets.append(target)
		if row.id=="letters":
			row.show_count = saved.active=="letters" or "letters" in saved.done
			row.current = 2 if "letters" in saved.done else 0
			if saved.active=="letters":
				var pages: Dictionary = _entry("letters",saved).documents
				for index: String in pages:
					if int(index)<saved.line and pages[index].get("layout","")!="small": row.current += 1
			if row.show_count: row.text = "写好给母亲与苏清禾的信"
		if row.id=="registration" and "trial_passed" not in saved.done:
			row.text = "回到邵定山处，听取考核结果"
			row.targets = [data.locations.trial_passed.duplicate(true)]
			row.targets[0].world_location_id = "base.world_location.qinglanzong"
		if row.id=="trial_battle" and needs_trial_rest(state):
			row.text = "前往考核台后方的休息处，休息一次"
			row.targets = [data.trial_rest_location.duplicate(true)]
			row.targets[0].world_location_id = "base.world_location.qinglanzong"
		if row.id=="reunion" and data.locations.has("reunion"):
			row.targets = [data.locations.reunion.duplicate(true)]
			row.targets[0].world_location_id = "base.world_location.qinglanzong"
		elif row.id=="reunion" and data.get("route_triggers",{}).has("reunion"):
			var trigger: Dictionary = data.route_triggers.reunion
			row.targets = [{"map_id":trigger.map_id,"point_id":trigger.to_point,"world_location_id":"base.world_location.qinglanzong"}]
		if row.id=="outpost" and saved.token_received:
			row.illustration = data.token_icon
	if "mother" not in saved.done: result.objectives.resize(1)
	elif not friends_farewells_done(saved): result.objectives.resize(4 if saved.token_received or show_outpost(state) else 3)
	else:
		# Beyond the two parallel farewells every objective is sequential.
		# Keep checked rows in the journal and reveal only the next action.
		for index in range(3,result.objectives.size()):
			if not result.objectives[index].completed:
				result.objectives.resize(index+1)
				break
	if "mother" in saved.done: result.objectives.pop_front()
	result.has_locked_next = not all_peaks_visited(state)
	result.people = []
	if result.stage_id=="mother": result.people.append(data.people.mother.duplicate(true))
	elif result.stage_id in ["check_token","road","gate","gate_passed","reunion_done"]:
		for person: String in ["outpost","shen"]: result.people.append(data.people[person].duplicate(true))
	else:
		for person: String in ["pharmacy","clinic"]: result.people.append(data.people[person].duplicate(true))
		if saved.token_received or state.narrative.flags.get(NAME_FLAG,false) or state.narrative.flags.get("base.story.xieyunshu.rescue_discussed",false):
			result.people.append(data.people.outpost.duplicate(true))
	if result.stage_id=="reunion_done": result.people = [data.people.shen.duplicate(true)]
	if result.stage_id in ["reunion_done","root_test_done","trial_preparation","trial_rest","trial_cleared"]:
		result.people = [data.people.shen.duplicate(true),data.people.examiner.duplicate(true)]
		if result.stage_id!="reunion_done": result.people.append(data.people.puppet.duplicate(true))
	if result.stage_id in ["registered","settled","homeward","letters","completed"] or "trial_passed" in saved.done:
		result.people = [data.people.registrar.duplicate(true),data.people.shen.duplicate(true)]
	result.rewards = data.rewards.duplicate(true)
	if "registration" in saved.done:
		var reward := registration_reward()
		result.rewards.append({"kind":"item","item_id":reward.item_id,"name":"听风","quantity":reward.quantity,"badge_text":"已收"})
	if result.stage_id=="mother":
		result.location = QuestTracking.location_card(data.locations.mother.map_id,"白沙村·母亲的家")
	elif result.stage_id in ["road","gate","gate_passed"]:
		result.location = QuestTracking.location_card(data.locations.gate.map_id,"青岚山道·青岚山门")
	elif result.stage_id in ["reunion_done","root_test_done","trial_preparation","trial_rest","trial_cleared","registered","settled","homeward","letters","completed"] or saved.active=="reunion":
		result.location = QuestTracking.location_card(data.locations.registration.map_id)
	else:
		result.location = QuestTracking.location_card(RiverQuest.TOWN)
	if result.stage_id=="trial_cleared" and "trial_passed" in saved.done: result.location.name = "青岚宗·执事堂"
	if result.stage_id=="settled": result.location.name = "青岚宗·七峰"
	if result.stage_id in ["registered","homeward","letters","completed"]: result.location.name = "青岚宗·我的住所"
	return result
