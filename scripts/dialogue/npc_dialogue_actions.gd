class_name NpcDialogueActions
extends RefCounted

static func command(state: MapLoadoutState, library: NpcDialogueLibrary, action: String, path: String, topic := "", context: Dictionary = {}) -> String:
	if library.definition.id=="base.npc.qianwanshun" and MerchantRoadQuest.shop_away(state): return "钱掌柜还没回铺，等他回来再聊吧。"
	if library.definition.id=="base.npc.suqinghe" and MountainSideQuests.outing_away(state,MountainSideQuests.QINGHE): return "清禾正在与你出游，回到医馆后再聊。"
	if library.definition.id=="base.npc.xieyunshu" and MountainSideQuests.xie_away(state): return "云舒暂时离柜，顾师兄正在代班。"
	if library.definition.id=="base.npc.suqinghe" and RiverQuest.doctor_away(state): return "清禾正在出诊，暂时不在医馆。"
	if library.definition.id==HomecomingQuest.MOTHER and state.map_location!=HomecomingQuest.data.home: return "请回家再和娘说话。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var day := WorldCalendar.current_day(candidate.calendar)
	var error := ""
	if action!="visit" and not candidate.narrative.npcs.has(library.definition.id): return "请先进入交谈。"
	if candidate.narrative.npcs.has(library.definition.id):
		error = library.upgrade_journal(candidate.narrative.npcs[library.definition.id],day,int(candidate.narrative.story_revision))
		if not error.is_empty(): return error
		error = library.journal_error(candidate.narrative.npcs[library.definition.id])
		if not error.is_empty(): return error
	QuestState.sync_flags(candidate)
	if library.definition.id=="base.npc.suqinghe" and action in ["visit","select"]:
		_record_clinic_meeting(candidate,action,topic)
	if library.definition.id=="base.npc.hantieshan" and (action=="visit" or (action=="select" and topic=="equipment")):
		_record_weapon_work(candidate,library)
	match action:
		"visit":
			error = DialogueJournal.visit(candidate.narrative,library,day,{"resources":context.get("resources",{}),"maxima":context.get("maxima",{}),"explored":candidate.map_visited})
			if error.is_empty(): DialogueGreetings.arrive(candidate.narrative,library,context,day)
		"select": error = DialogueJournal.select(candidate.narrative,library,topic,day,candidate.map_visited)
		"advance": error = DialogueJournal.advance(candidate.narrative,library,day)
		"after_treatment": DialogueGreetings.after_treatment(candidate.narrative,library)
		_: return "未知对话指令。"
	if not error.is_empty(): return error
	error = QuestState.after_dialogue(candidate,state.narrative,library.definition.id)
	if not error.is_empty(): return error
	if candidate.narrative==state.narrative and candidate.quests==state.quests: return ""
	var quest_changed := candidate.quests!=state.quests
	error = _publish(state,candidate,path)
	if error.is_empty() and quest_changed:
		preload("res://scripts/entry/save_checkpoints.gd").after_action(state,path,"quest_progress")
	return error

# Only the forge can enhance weapons. The +2 ledger survives selling the item.
static func _record_weapon_work(state: MapLoadoutState, library: NpcDialogueLibrary) -> void:
	const FLAG := "base.story.hantieshan.weapon_enhanced_twice"
	if state.narrative.flags.get(FLAG,false): return
	var npc: Dictionary = state.narrative.npcs.get(library.definition.id,{})
	for id: String in npc.get("seen",{}):
		if id not in npc.done and library.segments.get(id,{}).get("topic","")=="equipment": return
	for item: String in state.achievements.get("sets",{}).get("enhanced_kinds",{}):
		if state.records.get(item,{}).get("category","")=="weapon":
			DialogueConditions.apply_facts(state.narrative,[FLAG])
			return

# The first visit can still open the reunion. Another visit or a different
# conversation leaves the medical news unread, but the surprise has passed.
static func _record_clinic_meeting(state: MapLoadoutState, action: String, topic: String) -> void:
	if "registration" not in QinglanDepartureQuest.story(state).done: return
	if state.map_location!=MountainSideQuests.data.quests[MountainSideQuests.QINGHE].scenes.invite.location: return
	const VISITED := "base.story.suqinghe.return_visit"
	var flags: Dictionary = state.narrative.flags
	if (action=="visit" and flags.get(VISITED,false)) or (action=="select" and topic!="chat"):
		DialogueConditions.apply_facts(state.narrative,[MountainSideQuests.QINGHE_MET])
	if action=="visit": DialogueConditions.apply_facts(state.narrative,[VISITED])

# Creation screen will pass the two fields directly; never guess surname length.
static func set_player_name(state: MapLoadoutState, surname: String, given_name: String, path: String) -> String:
	var identity: Dictionary = state.narrative.identity.duplicate(true)
	identity.surname = surname
	identity.given_name = given_name
	if identity.has("full_name"): identity.full_name = surname + given_name
	if not DialogueJournal.valid_name(identity): return "姓名格式无效。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	prepared.state.narrative.identity = identity
	return _publish(state,prepared.state,path)

# Main-story integration explicitly sets facts; test cultivation rank is not a story fact.
static func set_story_flag(state: MapLoadoutState, flag: String, path: String) -> String:
	return set_story_flags(state,[flag],path)

# Small discoveries unlock their own conditional dialogue without advancing
# the main-story revision or granting either NPC an extra ordinary revisit.
static func valid_dialogue_fact(flag: Variant) -> bool:
	return flag is String and flag.begins_with("base.story.") and flag.length()>11 and flag.length()<=200

static func record_dialogue_fact(state: MapLoadoutState, flag: String, path: String) -> String:
	if not valid_dialogue_fact(flag): return "对话解锁标记无效。"
	if state.narrative.flags.get(flag,false): return ""
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	prepared.state.narrative.flags[flag] = true
	return _publish(state,prepared.state,path)

static func set_story_flags(state: MapLoadoutState, flags: Array, path: String) -> String:
	for flag: Variant in flags:
		if not flag is String or not flag.begins_with("base.story.") or flag.length()>200: return "剧情标记无效。"
	if flags.all(func(flag): return state.narrative.flags.get(flag,false)): return ""
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	DialogueConditions.apply_flags(prepared.state.narrative,flags)
	return _publish(state,prepared.state,path)

static func _publish(state: MapLoadoutState, candidate: MapLoadoutState, path: String) -> String:
	preload("res://scripts/quests/growth_chronicles.gd").record_new(state.quests, state.narrative, candidate.quests, candidate.narrative, candidate.calendar)
	# Validate before replacing the working save, including revision overflow.
	if not DialogueJournal.valid_record(candidate.narrative): return "人物姓名或对话存档无效，原记录保留。"
	var error := MapLoadoutStore.save(candidate,path)
	if not error.is_empty(): return error
	return state.restore(candidate.snapshot())
