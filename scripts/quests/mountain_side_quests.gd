class_name MountainSideQuests
extends RefCounted
## Data-authored local stories. Cursor, receipts, money and records share one save.
const PARCEL := "quest.prologue.shanmenwaidebaofu"
const NAME := "quest.prologue.jielaidexianming"
const MARKS := "quest.prologue.chaohenjiuji"
const JOURNAL := "quest.exploration.shanhailiuhen"
const QINGHE := "quest.character.banriqingxian"
const YUNSHU := "quest.character.gushujiyuan"
const GRAIN := "quest.prologue.huaqianmaigu"
const SHEN := "quest.character.xiahuibudaishu"
const BOAT := "quest.character.yourenjiechuan"
const CHESS := "quest.character.niangdezhepanqi"
const PRESCRIPTION := "quest.character.yaofangzhiwai"
const FoxReturn = preload("res://scripts/quests/fox_return_quest.gd")
const FOX := FoxReturn.ID
const Ali = preload("res://scripts/quests/ali_spring_quest.gd")
const SPRING := Ali.ID
const Memories = preload("res://scripts/quests/ali_travel_memories.gd")
const BRIDGE := "quest.main.qiaoshangfengliang"
const BRIDGE_FINISHED := "base.story.qiaoshangfengliang.completed"
const GARDEN_STEPS := ["platform","door","arch","court","bloom","memory","pavilion","welcome"]
const DOOR := Ali.SHRINE+".point.n23"
const GARDEN := "base.map.quyu.dongtian"
const GARDEN_ENTRY := GARDEN+".point.n01"
const DOOR_ENCOUNTER := "base.map_event.wumingjiuci.encounter_n23"
const CLINIC_RETURN := "base.dialogue.suqinghe.story.return"
const CLINIC_LETTER := "base.dialogue.suqinghe.story.letter"
const AMAO_RETURN := "base.story.suqinghe.amao_return"
const MEAL_VISIT := "base.story.mother.meal_this_visit"
# Only outings remove a companion from their usual post.
const CHARACTERS := [QINGHE,YUNSHU,BOAT]
const QINGHE_MET := "base.story.suqinghe.met_after_return"
const REVISIT := {QINGHE:"clinic_choice",YUNSHU:"counter_choice"}
const IDS := [PARCEL,NAME,MARKS,PRESCRIPTION,QINGHE,YUNSHU,GRAIN,SHEN,BOAT,CHESS,FOX,SPRING,BRIDGE]
const PREFIX := "base.map_event.quest.mountain_sides."
const XU_KNOWN := "base.story.xuchanghai.name_known"
static var data: Dictionary = _load_data()

static func _load_data() -> Dictionary:
	var result: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/mountain_side_stories.json"))
	for file in ["character_outings","grain_for_flowers","shen_visit","yunshu_boat","mother_chess","qinghe_prescription","fox_return","bridge_breeze"]:
		var extra: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/"+file+".json"))
		result.quests.merge(extra.quests)
		result.speakers.merge(extra.speakers)
	result.quests.merge(Ali.data.quests)
	result.speakers.merge(Ali.data.speakers)
	return result

static func initial() -> Dictionary:
	return {"active":"","line":0,"location":{},"done":[],"transfers":[],"sponsored_transfers":[],"reward_pending":false,"unmet":false,"accepted_at":0,"updated_at":0,"accepted_location":"","records":{},"variant":"","deferred":false,"outing_started":false}

static func story(state: MapLoadoutState, id: String) -> Dictionary:
	return state.quests[id]

static func _mark_interpreted(mark: String, done: Array) -> bool:
	return ("explain" if mark=="landing" else "compile") in done

# In the four-stop prototype N04 could bloom before the two walk-up scenes existed.
static func _garden_progress(raw: Dictionary) -> Dictionary:
	if (raw.get("done")==["platform","door"] and raw.get("active")=="bloom") or raw.get("done")==["platform","door","bloom"]:
		var restored := raw.duplicate(true)
		restored.done.insert(2,"arch")
		restored.done.insert(3,"court")
		return restored
	return raw

static func normalized(raw: Dictionary, id: String = "") -> Dictionary:
	var result := (_garden_progress(raw) if id==BRIDGE else raw).duplicate(true)
	result.sponsored_transfers = result.get("sponsored_transfers", [])
	for key: String in ["variant","deferred","outing_started"]: result[key] = result.get(key,initial()[key])
	for key in ["line","accepted_at","updated_at"]: result[key] = int(result[key])
	if id==MARKS:
		# Only restore interpretations supported by completed scenes and existing observations.
		for mark: String in result.records:
			var record: Dictionary = result.records[mark]
			record.observed_at = int(record.observed_at)
			if _mark_interpreted(mark,result.done): record.status = "interpreted"
	if data.quests.has(id) and data.quests[id].scenes.has(result.active):
		var scene: Dictionary = data.quests[id].scenes[result.active]
		if result.location in scene.get("legacy_locations", []):
			result.location = scene.location.duplicate(true)
	return result

static func valid(id: String, raw: Variant) -> bool:
	if not raw is Dictionary: return false
	for key in ["active","accepted_location"]:
		if not raw.get(key) is String: return false
	for key in ["done","transfers"]:
		if not raw.get(key) is Array: return false
	for key in ["reward_pending","unmet"]:
		if not raw.get(key) is bool: return false
	for key in ["line","accepted_at","updated_at"]:
		if not WorldCalendar.integer_between(raw.get(key),0,1000 if key=="line" else WorldCalendar.MAX_DAY): return false
	if not raw.get("location") is Dictionary or not raw.get("records") is Dictionary: return false
	var def: Dictionary = data.quests[id]
	if raw.has("memories") and not Memories.valid(def.scenes.get(raw.active,{}),raw.memories): return false
	var variant: Variant = raw.get("variant", "")
	if not variant is String or not raw.get("deferred",false) is bool or not raw.get("outing_started",false) is bool: return false
	if id==FOX and not FoxReturn.valid(raw,def): return false
	if id==SPRING and not Ali.valid(raw,def): return false
	if id==BRIDGE:
		raw = _garden_progress(raw)
		if raw.done!=GARDEN_STEPS.slice(0,raw.done.size()): return false
		if not raw.active.is_empty() and (raw.done.size()>=GARDEN_STEPS.size() or raw.active!=GARDEN_STEPS[raw.done.size()]): return false
		if raw.accepted_location.is_empty()!=raw.done.is_empty(): return false
		if raw.has("returned") and (raw.returned!=true or "door" not in raw.done): return false
		if raw.has("approaching_crest"):
			if raw.approaching_crest!=true or raw.active!="arch" or raw.location!=_start_location(def.scenes.arch): return false
			if raw.line!=def.scenes.arch.arch_route.crest_line: return false
	if id not in CHARACTERS and id not in [GRAIN,SHEN,PRESCRIPTION,FOX,SPRING]:
		if raw.get("deferred",false) or raw.get("outing_started",false): return false
		if not variant.is_empty() and id!=BRIDGE and (id!=MARKS or raw.active!="compile"): return false
	if not variant.is_empty() and not def.scenes.get(raw.active,{}).get("variants",{}).has(variant): return false
	if id not in [FOX,SPRING] and raw.get("deferred",false) and (raw.active!="invite" or raw.get("outing_started",false)): return false
	if id==CHESS and (raw.done.is_empty() and raw.active.is_empty())!=raw.accepted_location.is_empty(): return false
	if id in [GRAIN,SHEN,PRESCRIPTION]:
		if raw.get("outing_started",false): return false
		if raw.get("deferred",false) and raw.line!=def.scenes.invite.choice_line: return false
		if def.scenes.get(raw.active,{}).has("choice_keys"):
			var has_chosen: bool = raw.line>def.scenes[raw.active].choice_line
			if has_chosen==variant.is_empty(): return false
			if raw.active in raw.transfers: return false
	if id==PRESCRIPTION:
		if raw.done!=["invite","shop","report","followup"].slice(0,raw.done.size()): return false
		if (raw.active.is_empty() and raw.done.is_empty())!=raw.accepted_location.is_empty(): return false
		if variant=="again" and raw.line!=def.scenes.invite.choice_line: return false
		if raw.updated_at<raw.accepted_at: return false
	if id==SHEN:
		if raw.done not in [[],["invite"],["invite","lesson"],["invite","lesson","revisit"]]: return false
		if raw.has("uses_notes")!=("invite" in raw.done) or not raw.get("uses_notes",false) is bool: return false
		if (raw.done==["invite"])!=(raw.active=="lesson"): return false
		if raw.active=="invite" and variant in ["again","later"] and raw.line!=def.scenes.invite.choice_line: return false
		if raw.active.is_empty() and not variant.is_empty(): return false
		if (raw.active.is_empty() and raw.done.is_empty())!=raw.accepted_location.is_empty(): return false
		if raw.updated_at<raw.accepted_at: return false
	if id in CHARACTERS:
		var choice_line := _invite_choice(def,variant)
		if raw.get("deferred",false) and raw.line!=choice_line: return false
		if id==BOAT and variant=="again" and raw.line<choice_line: return false
		# A companion leaves only after the choice, and keeps the receipt after returning.
		var agreed: bool = "invite" in raw.done or (raw.active=="invite" and raw.line>choice_line)
		if raw.get("outing_started",false)!=agreed: return false
	var sponsored: Variant = raw.get("sponsored_transfers", [])
	if not sponsored is Array: return false
	var sponsored_seen := {}
	for step: Variant in sponsored:
		if not step is String or sponsored_seen.has(step) or step not in raw.transfers: return false
		if not def.scenes.has(step) or not def.scenes[step].has("shortfall_lines"): return false
		sponsored_seen[step] = true
	if raw.accepted_location not in ["",def.accepted_location] and raw.accepted_location not in def.get("legacy_accepted_locations",[]): return false
	var before_acceptance: bool = id==BRIDGE and raw.active=="platform"
	if raw.accepted_location.is_empty() and not before_acceptance and (not raw.done.is_empty() or not raw.transfers.is_empty() or not raw.active.is_empty()): return false
	var seen := {}
	for step: Variant in raw.done:
		if not step is String or not def.scenes.has(step) or seen.has(step): return false
		seen[step] = true
		for req: String in def.scenes[step].requires:
			if req not in raw.done: return false
		if def.scenes[step].has("transfer") and step not in raw.transfers: return false
	seen.clear()
	for step: Variant in raw.transfers:
		if not step is String or not def.scenes.has(step) or not def.scenes[step].has("transfer") or seen.has(step): return false
		if step not in raw.done and raw.active!=step: return false
		seen[step] = true
	if id!=MARKS and not raw.records.is_empty(): return false
	if id==MARKS:
		for mark: Variant in raw.records:
			if not def.marks.has(mark) or not raw.records[mark] is Dictionary: return false
			var record: Dictionary = raw.records[mark]
			if record.get("status") not in ["observed","interpreted"] or not WorldCalendar.integer_between(record.get("observed_at"),0,WorldCalendar.MAX_DAY): return false
			if def.marks[mark].scene not in raw.done: return false
			if record.status=="interpreted" and not _mark_interpreted(mark,raw.done): return false
		for mark: String in def.marks:
			if def.marks[mark].scene in raw.done and not raw.records.has(mark): return false
	if raw.active.is_empty(): return raw.line==0 and raw.location.is_empty() and not raw.reward_pending and not raw.unmet
	if not def.scenes.has(raw.active) or raw.active in raw.done: return false
	var scene: Dictionary = def.scenes[raw.active]
	# Old arch saves were made at the west end. Finish those in place.
	if raw.location!=scene.location and raw.location!=_start_location(scene) and raw.location not in scene.get("legacy_locations", []): return false
	if raw.unmet and not scene.has("unmet_lines"): return false
	var current := event(id,raw.active,raw.unmet,raw.active in sponsored,variant)
	Memories.apply(current,raw.get("memories",[]))
	if id==FOX and raw.active=="settle": FoxReturn.settlement(current,def,raw)
	if id==SPRING: Ali.adapt(current,raw)
	var count: int = current.lines.size()
	if raw.line>=count: return false
	for req: String in scene.requires:
		if req not in raw.done: return false
	var transfer: Dictionary = current.get("transfer",{})
	if raw.reward_pending and not completion_offer(id,raw,current):
		if transfer.is_empty() or raw.line!=transfer.line or raw.active in raw.transfers: return false
	# Confirming a transfer records it and advances past its line in the same save.
	if not transfer.is_empty() and (raw.line>transfer.line)!=(raw.active in raw.transfers): return false
	return true

# A missing variant keeps the original ending, including interrupted old saves.
static func _volume_motive(quests: Dictionary) -> String:
	var home: Dictionary = quests.get(HomecomingQuest.ID,{})
	return home.get("motive","") if home.get("guidance_completed",false) else ""

static func _boat_prerequisites(quests: Dictionary) -> bool:
	var chapter: Array = quests.get(QinglanDepartureQuest.ID,{}).get("done",[])
	return "registration" in chapter and "residence" in chapter and "return" in quests.get(YUNSHU,{}).get("done",[])

static func valid_companions(quests: Dictionary) -> bool:
	var bridge: Dictionary = quests.get(BRIDGE,{})
	var departure: Dictionary = quests.get(QinglanDepartureQuest.ID,{})
	if departure.get("active")=="return_plan" or "return_plan" in departure.get("done",[]):
		if "welcome" not in bridge.get("done",[]): return false
	if not bridge.get("active","").is_empty() or not bridge.get("done",[]).is_empty():
		if "return" not in quests.get(SPRING,{}).get("done",[]): return false
	if not quests.get(PRESCRIPTION,{}).get("accepted_location","").is_empty() and quests.get(MerchantRoadQuest.ID,{}).get("stage")!="completed": return false
	if quests.get(QINGHE,{}).get("variant")=="empty_cart" and "followup" not in quests.get(PRESCRIPTION,{}).get("done",[]): return false
	if not quests.get(CHESS,{}).get("accepted_location","").is_empty() and "residence" not in quests.get(QinglanDepartureQuest.ID,{}).get("done",[]): return false
	if not quests.get(BOAT,{}).get("accepted_location","").is_empty() and not _boat_prerequisites(quests): return false
	var visit: Dictionary = quests.get(SHEN,{})
	if not visit.get("accepted_location","").is_empty():
		var chapter: Dictionary = quests.get(QinglanDepartureQuest.ID,{})
		if "letters" not in chapter.get("done",[]): return false
		if chapter.has("letters_day") and visit.accepted_at<=chapter.letters_day: return false
	var volume: String = quests.get(MARKS,{}).get("variant","")
	if not volume.is_empty() and volume!=_volume_motive(quests): return false
	var registered: bool = "registration" in quests.get(QinglanDepartureQuest.ID,{}).get("done",[])
	var name_done: Array = quests.get(NAME,{}).get("done",[])
	var occupied := "help" in name_done and "snacks" not in name_done
	for id: String in CHARACTERS:
		var saved: Dictionary = quests.get(id,{})
		if saved.get("variant","")=="joined" and not registered: return false
		if saved.get("outing_started",false) and data.quests[id].final not in saved.done:
			if occupied: return false
			occupied = true
	return true

static func configuration_error() -> String:
	for id: String in IDS:
		var def: Dictionary = data.quests[id]
		if id==FOX:
			var issue := FoxReturn.configuration_error(def,data.speakers)
			if not issue.is_empty(): return issue
		if id==SHEN:
			for field in ["prompt","visit","resume","reinvite_prompt","reinvite","revisit_prompt","revisit"]:
				var caption: Variant = def.get("door",{}).get(field)
				if not caption is String or caption.strip_edges().is_empty(): return "住所应门选项缺少文字。"
		if id in CHARACTERS and (not def.get("name_wait") is String or def.name_wait.strip_edges().is_empty()): return "缺少同行期间的任务指引。"
		if REVISIT.has(id) and def.has(REVISIT[id]):
			var options: Variant = def[REVISIT[id]]
			if not options is Dictionary: return "重访选项配置无效。"
			for field in ["prompt","visit","resume"]:
				if not options.get(field) is String or options[field].strip_edges().is_empty(): return "重访选项缺少文字。"
		if def.final=="" and def.has("next_objective"):
			for target: Dictionary in def.next_objective.targets:
				if target.is_empty() or not MapLoadoutState.valid_map_location(target): return "后续任务地点无效。"
		elif not def.scenes.has(def.final): return "支线缺少结尾。"
		if id==BRIDGE:
			if def.final!=GARDEN_STEPS.back() or def.scenes.keys()!=GARDEN_STEPS: return "洞天场次或结尾无效。"
			var route: Variant = def.scenes.arch.get("arch_route")
			if not route is Dictionary or route.get("route_id")!=GARDEN+".route.r01": return "洞天拱桥路线无效。"
			if typeof(route.get("steps"))!=TYPE_FLOAT or typeof(route.get("crest"))!=TYPE_FLOAT or not (0.0<route.steps and route.steps<route.crest and route.crest<1.0):
				return "拱桥对白应依次停在石阶和桥心。"
			if not WorldCalendar.integer_between(route.get("crest_line"),1,def.scenes.arch.lines.size()-1): return "桥心对白起句无效。"
			var bloom: Dictionary = def.scenes.get("bloom",{})
			var revival: Dictionary = def.get("revival",{})
			if bloom.get("location",{}).get("map_id")!=GARDEN or bloom.get("lines",[]).size()!=bloom.get("line_speakers",[]).size():
				return "洞天复苏缺少地点或对白。"
			if not WorldCalendar.integer_between(bloom.get("revival_after_line"),0,bloom.get("lines",[]).size()-2) or bloom.line_speakers[bloom.revival_after_line]!="base.npc.ali":
				return "洞天复苏需要接在阿璃说完话之后。"
			if not revival.get("texture") is String or not ResourceLoader.exists(revival.texture,"Texture2D") or not revival.get("world_card") is Dictionary:
				return "洞天复苏底图或地点信息无效。"
			if not revival.world_card.get("picture") is String or not ResourceLoader.exists(revival.world_card.picture,"Texture2D"):
				return "洞天复苏缩略图无效。"
			var water: Variant = def.get("water_stage")
			if not water is Dictionary or not water.get("title_image") is String or not ResourceLoader.exists(water.title_image,"Texture2D"):
				return "洞天水灵气吊牌无效。"
			if water.has("after_scene"):
				var gate: Variant = water.after_scene
				if not gate is Dictionary or not gate.get("quest_id") is String or not gate.get("scene") is String or gate.quest_id.is_empty() or gate.scene.is_empty():
					return "洞天水灵气阶段缺少剧情条件。"
				var card: Variant = water.get("world_card")
				if not card is Dictionary or not card.get("phrase") is String or not card.get("description") is String:
					return "洞天水灵气阶段缺少世界地图介绍。"
				for path: Variant in [water.get("texture"),card.get("picture")]:
					if not path is String or not ResourceLoader.exists(path,"Texture2D"):
						return "洞天水灵气底图和缩略图须同时配置。"
			for field in ["duration","feather"]:
				if typeof(revival.get(field)) not in [TYPE_INT,TYPE_FLOAT] or revival[field]<=0: return "洞天复苏渐变参数无效。"
		if id==PRESCRIPTION and not WorldCalendar.integer_between(def.get("delay_days"),1,WorldCalendar.MAX_DAY): return "医馆开场日期无效。"
		var xp_error := QuestState.experience_error(def.rewards)
		if not xp_error.is_empty(): return xp_error
		if def.has("completion_reward"):
			var reward: Dictionary = def.completion_reward
			if not str(reward.get("id","")).begins_with("base.map_reward.") or reward.get("item_id")!=MapGatheringRewards.SPIRIT_STONE_ID or not WorldCalendar.integer_between(reward.get("quantity"),1,10000): return "支线完成谢礼配置无效。"
		for key: String in def.scenes:
			var scene: Dictionary = def.scenes[key]
			if scene.has("line_audio"):
				var cue: Variant = scene.line_audio
				if not cue is Dictionary or not WorldCalendar.integer_between(cue.get("line"),1,scene.lines.size()-1): return "支线音效触发句无效。"
				if not cue.get("file") is String or not ResourceLoader.exists(cue.file,"AudioStreamWAV") or typeof(cue.get("gain_db")) not in [TYPE_INT,TYPE_FLOAT]: return "支线对白音效配置无效。"
			if scene.has("continues_to"):
				if not def.scenes.has(scene.continues_to) or def.scenes[scene.continues_to].location!=scene.location or key not in def.scenes[scene.continues_to].requires: return "连续剧情配置无效。"
			if scene.has("agree_scene"):
				var following: Dictionary = def.scenes.get(scene.agree_scene,{})
				if following.get("location")!=scene.location or key not in following.requires: return "应邀后的对白衔接无效。"
			if scene.has("choice_line") and not WorldCalendar.integer_between(scene.choice_line,0,scene.lines.size()-(1 if scene.has("agree_scene") else 2)): return "邀约选择位置无效。"
			if scene.has("reply_line") and (not WorldCalendar.integer_between(scene.reply_line,0,scene.lines.size()-2) or scene.get("reply_label","").strip_edges().is_empty()): return "接话位置或文字无效。"
			for index: String in scene.get("notes_lines",{}):
				if not index.is_valid_int() or int(index)<0 or int(index)>=scene.choice_line or scene.notes_lines[index].is_empty(): return "借阅笔记的替换句无效。"
			if scene.has("choice_keys"):
				if not scene.has("choice_line") or scene.choice_keys.size()!=2 or scene.choice_keys[0]==scene.choice_keys[1]: return "支线选择配置无效。"
				if id==GRAIN and (not scene.has("transfer") or scene.transfer.line<=scene.choice_line): return "试买谢礼应在选择之后。"
				for option: String in scene.choice_keys:
					var branch: Dictionary = scene.get("variants",{}).get(option,{})
					if branch.get("lines",[]).is_empty() or branch.lines.size()!=branch.get("line_speakers",[]).size(): return "支线选择缺少对应对白。"
			for variant: String in scene.get("variants",{}):
				for line: String in scene.variants[variant].get("line_overrides",{}):
					if not line.is_valid_int() or int(line)<0 or int(line)>=scene.lines.size(): return "支线替换句位置无效。"
				var alternate := event(id,key,false,false,variant)
				if alternate.get("defer_lines",[]).size()!=alternate.get("defer_speakers",[]).size(): return "暂缓对白与说话人数量不匹配。"
				if scene.variants[variant].has("choice_line"):
					if key!="invite" or not WorldCalendar.integer_between(alternate.choice_line,0,alternate.lines.size()-2): return "邀约分支选择位置无效。"
				elif not scene.has("choice_keys") and not (id==MARKS and key=="compile") and alternate.lines.size()!=scene.lines.size(): return "人物对白版本长度无效。"
				var branch_error := DialogueJournal.female_lines_error(alternate)
				if not branch_error.is_empty(): return branch_error
				if alternate.line_speakers.size()!=alternate.lines.size(): return "人物对白与说话人数量不匹配。"
				for i in alternate.lines.size():
					if alternate.lines[i].is_empty() or not data.speakers.has(alternate.line_speakers[i]): return "支线分支说话人无效。"
			var memory_error := Memories.configuration_error(scene,data.speakers)
			if not memory_error.is_empty(): return memory_error
			if not MapLoadoutState.valid_map_location(scene.location) or scene.location.is_empty(): return "支线地点无效。"
			for req: String in scene.requires:
				if not def.scenes.has(req): return "支线前置无效。"
			for variant: bool in [false,true] if scene.has("unmet_lines") else [false]:
				var ev := event(id,key,variant)
				var female_error := DialogueJournal.female_lines_error(ev)
				if not female_error.is_empty(): return female_error
				if ev.lines.is_empty() or ev.lines.size()!=ev.line_speakers.size(): return "支线对白数量不匹配。"
				for i in ev.lines.size():
					if ev.lines[i].is_empty() or not data.speakers.has(ev.line_speakers[i]): return "支线说话人无效。"
			if scene.has("transfer"):
				if scene.transfer.kind not in ["grant_item","take_item","grant_coins","spend_coins"] or not WorldCalendar.integer_between(scene.transfer.line,0,scene.lines.size()-1): return "支线交付配置无效。"
			if id==SPRING and key=="spring":
				if not scene.has("transfer") or not WorldCalendar.integer_between(scene.get("jade_fall_line"),1,int(scene.transfer.line)-1):
					return "碧灵玉落入阿璃掌心的对白位置无效。"
				if not WorldCalendar.integer_between(scene.get("array_lift_line"),int(scene.transfer.line)+2,scene.lines.size()-2):
					return "碧灵玉再次引动古阵的对白位置无效。"
			if scene.has("shortfall_lines"):
				if scene.get("transfer",{}).get("kind") != "spend_coins": return "请客分支必须对应灵石付款。"
				if not scene.shortfall_lines is Array or not scene.get("shortfall_speakers") is Array: return "请客分支对白必须为数组。"
				var alternate := event(id,key,false,true)
				if alternate.lines.size() <= scene.transfer.line or alternate.lines.size() != alternate.line_speakers.size(): return "请客分支对白数量不匹配。"
				for i in alternate.lines.size():
					if not alternate.lines[i] is String or alternate.lines[i].is_empty() or not data.speakers.has(alternate.line_speakers[i]): return "请客分支对白无效。"
					if i <= scene.transfer.line and (alternate.lines[i] != scene.lines[i] or alternate.line_speakers[i] != scene.line_speakers[i]): return "请客分支付款前游标必须一致。"
	return ""

static func accepted(state: MapLoadoutState, id: String) -> bool:
	# A conversation at home leaves a completed memory, never a travel objective.
	if id==SPRING:
		var progress := story(state,id)
		return Ali.Roster.transformed(state.narrative) or (progress.active=="form" and progress.line>=data.quests[id].scenes.form.reveal_line)
	if id==CHESS: return completed(state,id)
	if id==BOAT: return story(state,id).outing_started
	if id in [GRAIN,SHEN,PRESCRIPTION,FOX]: return "invite" in story(state,id).done
	return not story(state,id).accepted_location.is_empty()

static func completed(state: MapLoadoutState, id: String) -> bool:
	return data.quests[id].final in story(state,id).done

static func door_open(state: MapLoadoutState) -> bool:
	return "door" in state.quests.get(BRIDGE,{}).get("done",[])

static func garden_revived(state: MapLoadoutState) -> bool:
	return _garden_revived(state.quests)

static func _garden_revived(quests: Variant) -> bool:
	# The save browser can supply an unvalidated legacy record.
	if not quests is Dictionary or not quests.get(BRIDGE) is Dictionary: return false
	var saved: Dictionary = quests[BRIDGE]
	if saved.get("done") is Array and "bloom" in saved.done: return true
	return saved.get("active")=="bloom" and typeof(saved.get("line")) in [TYPE_INT,TYPE_FLOAT] and saved.line>data.quests[BRIDGE].scenes.bloom.revival_after_line

static func garden_stage(quests: Variant) -> Dictionary:
	if not _garden_revived(quests): return {}
	var garden: Dictionary = data.quests[BRIDGE]
	# Merely importing water artwork must never advance the story.
	var water: Dictionary = garden.water_stage
	if water.get("after_scene") is Dictionary and water.has("texture") and water.get("world_card") is Dictionary:
		var gate: Dictionary = water.after_scene
		var progress: Variant = quests.get(gate.get("quest_id",""))
		if progress is Dictionary and progress.get("done") is Array and gate.get("scene") in progress.done:
			return water
	return garden.revival

static func garden_card(quests: Variant) -> Dictionary:
	return garden_stage(quests).get("world_card",{})

static func garden_target(state: MapLoadoutState) -> String:
	if not door_open(state) or completed(state,BRIDGE): return ""
	var next: String = GARDEN_STEPS[story(state,BRIDGE).done.size()]
	return data.quests[BRIDGE].scenes[next].location.point_id

# Navigation still leads to N02. A route conversation belongs to the last
# node actually visited, so neither stop reveals the road beyond the bridge.
static func _start_location(scene: Dictionary) -> Dictionary:
	if scene.has("arch_route"): return {"map_id":GARDEN,"point_id":GARDEN_ENTRY}
	return scene.location

static func crossing_door(state: MapLoadoutState) -> bool:
	var saved := story(state,BRIDGE)
	return saved.active=="door" and saved.line==data.quests[BRIDGE].scenes.door.lines.size()-1

static func door_trip_allowed(state: MapLoadoutState, from: String, to: String) -> bool:
	if state.map_location.get("point_id")!=from: return false
	if from==GARDEN_ENTRY: return to==DOOR and door_open(state)
	return from==DOOR and to==GARDEN_ENTRY and (crossing_door(state) or story(state,BRIDGE).get("returned",false))

# Only mutate the staged destination. The saved last line remains retryable until commit_arrival.
static func land_at_door(state: MapLoadoutState) -> String:
	var saved := story(state,BRIDGE)
	match state.map_location.get("point_id"):
		GARDEN_ENTRY:
			if crossing_door(state):
				_finish(state,BRIDGE)
				saved.updated_at = WorldCalendar.current_day(state.calendar)
			elif not saved.get("returned",false): return "石门尚未开启。"
			elif completed(state,BRIDGE): Ali.Roster.enter_garden(state.narrative)
		DOOR:
			if not door_open(state): return "尚未穿过石门。"
			Ali.Roster.leave_garden(state.narrative)
			saved.returned = true
		_: return "石门落点与剧情不符。"
	return ""

static func completion_experience(id: String) -> int:
	return QuestState.completion_experience(data.quests[id].rewards)

static func dock_travel_unlocked(state: MapLoadoutState) -> bool:
	# Completion is authoritative, including saves made before the benefit existed.
	return completed(state,MARKS)

static func available(state: MapLoadoutState, id: String) -> bool:
	if accepted(state,id): return true
	if id==NAME and outing_blocked(state,NAME): return false
	match data.quests[id].gate:
		"after_ali_return": return completed(state,SPRING)
		"ali_at_pool": return Ali.Roster.joined(state.narrative,Ali.Roster.FOX)
		FoxReturn.GATE: return FoxReturn.unlocked(state.growth)
		"settled_home":
			var chapter := QinglanDepartureQuest.story(state)
			var home: Dictionary = HomecomingQuest.data.home
			if state.map_location!=home or "residence" not in chapter.done or "registration" not in chapter.done: return false
			if not HomecomingQuest.arrival(state,home.map_id,home.point_id).is_empty() or not QinglanDepartureQuest.arrival(state,home.map_id,home.point_id).is_empty(): return false
			# Keep an older game in progress, including the cut between door and seat.
			if not story(state,id).accepted_location.is_empty(): return true
			return "letters" in chapter.done and HomecomingQuest.topic_done(state,"home_meal") and not state.narrative.flags.get(MEAL_VISIT,false)
		"after_tree_reunion":
			var flags: Dictionary = state.narrative.flags
			return _boat_prerequisites(state.quests) and flags.get("base.story.qinglan.first_town_return",false) and flags.get("base.story.xieyunshu.knows_joined",false)
		"after_letters":
			var chapter := QinglanDepartureQuest.story(state)
			# A later garden visit can change updated_at in a legacy chapter.
			# A knock already heard remains available, including after deferral.
			if story(state,id).active=="invite": return "letters" in chapter.done
			return "letters" in chapter.done and WorldCalendar.current_day(state.calendar)>chapter.get("letters_day",chapter.updated_at)
		"settled_return":
			var done: Array = QinglanDepartureQuest.story(state).done
			# A visit before the letters can unlock clinic errands, never the walk.
			return "registration" in done and "residence" in done and "letters" in done and state.narrative.flags.get("base.story.qinglan.first_town_return",false) and _clinic_reunion_clear(state)
		"merchant_reopened":
			var road := MerchantRoadQuest.story(state)
			return road.stage=="completed" and WorldCalendar.current_day(state.calendar)-road.updated_at>=data.quests[id].delay_days
		"river_closing": return RiverQuest.done(state,"closing")
		"token": return QinglanDepartureQuest.story(state).token_received
		"mountain": return QinglanDepartureQuest.farewells_done(QinglanDepartureQuest.story(state))
	return true

static func xu_known(_state: MapLoadoutState) -> bool:
	# The player grew up in Baishacun. Xu is an established family acquaintance,
	# regardless of whether the fishing-net quest has been accepted. Keep legacy
	# unmet cursors readable, but do not start a stranger introduction in new play.
	return true

static func xie_away(state: MapLoadoutState) -> bool:
	var done: Array = story(state,NAME).done
	return ("help" in done and "snacks" not in done) or outing_away(state,YUNSHU) or outing_away(state,BOAT)

static func outing_away(state: MapLoadoutState, id: String) -> bool:
	return story(state,id).get("outing_started",false) and not completed(state,id)

static func outing_blocked(state: MapLoadoutState, id: String) -> bool:
	for other: String in CHARACTERS:
		if other!=id and outing_away(state,other): return true
	return id in CHARACTERS and "help" in story(state,NAME).done and not completed(state,NAME)

static func _invite_choice(def: Dictionary, variant: String) -> int:
	var invitation: Dictionary = def.scenes.invite
	return int(invitation.get("variants",{}).get(variant,{}).get("choice_line",invitation.choice_line))

static func choosing(state: MapLoadoutState, id: String) -> bool:
	var saved := story(state,id)
	if id==SPRING: return saved.active=="array" and not saved.deferred and saved.line==data.quests[id].scenes.array.choice_line
	if id==FOX:
		return not saved.deferred and saved.active in ["invite","settle"] and saved.line==current_event(state,id).get("choice_line",-1)
	if id in [GRAIN,SHEN,PRESCRIPTION]:
		return not saved.deferred and saved.line==data.quests[id].scenes.get(saved.active,{}).get("choice_line",-1)
	return id in CHARACTERS and not saved.deferred and saved.active=="invite" and saved.line==_invite_choice(data.quests[id],saved.variant) and not saved.outing_started

static func _variant(state: MapLoadoutState, id: String, key: String) -> String:
	var variants: Dictionary = data.quests[id].scenes[key].get("variants",{})
	if id==BRIDGE and key=="door" and RiverQuest.done(state,"stone_door"): return "pushed"
	if id==PRESCRIPTION and key=="report" and WorldCalendar.current_day(state.calendar)>story(state,id).updated_at: return "late"
	if id==QINGHE and key=="invite" and completed(state,PRESCRIPTION): return "empty_cart"
	if id==BOAT and key=="bridge":
		var heard: Array = state.narrative.npcs.get("base.npc.xieyunshu",{}).get("done",[])
		return "remembered" if "base.dialogue.xieyunshu.visit.07" in heard else ""
	if id==SHEN and key=="invite":
		return "" if QinglanDepartureQuest.story(state).get("book_invited",false) and QinglanDepartureQuest.has_guide_book(state) else "legacy"
	if id==MARKS and key=="compile":
		var motive := _volume_motive(state.quests)
		return motive if variants.has(motive) else ""
	var done: Array = QinglanDepartureQuest.story(state).done
	if id==QINGHE and key=="return" and "registration" in done and variants.has("joined"):
		return "joined"
	if variants.has("returned") and "gate" in done:
		if variants.has("gate_visit") and "residence" not in done: return "gate_visit"
		return "returned"
	if id==YUNSHU and key=="invite":
		if "registration" in done and variants.has("joined"): return "joined"
		if "outpost" in done: return "late"
		if not state.narrative.flags.get(QinglanDepartureQuest.NAME_FLAG,false): return "unmet"
	return ""

static func entered_region(state: MapLoadoutState, map_id: String) -> void:
	var case_file := story(state,PRESCRIPTION)
	if map_id==RiverQuest.TOWN and "report" in case_file.done and "followup" not in case_file.done:
		DialogueConditions.apply_facts(state.narrative,[AMAO_RETURN])
	var revisit: Dictionary = data.quests[GRAIN].scenes.revisit
	if map_id==revisit.location.map_id and completed(state,GRAIN):
		DialogueConditions.apply_facts(state.narrative,[revisit.on_return_flag])

static func scene_ready(state: MapLoadoutState, id: String, key: String) -> bool:
	var saved := story(state,id)
	if key in saved.done or not available(state,id): return false
	if id==SPRING: return Ali.ready(state,key)
	if id==BRIDGE and key=="door" and not MapEventRegistry.story_allowed(state,DOOR): return false
	if id==PRESCRIPTION and key!="shop":
		if RiverQuest.doctor_away(state) or outing_away(state,QINGHE) or not _clinic_reunion_clear(state): return false
		if key=="followup" and not _followup_due(state): return false
	# A player who came to report back or attend the follow-up gets that visit first.
	if id==QINGHE and key=="invite" and clinic_letter_pending(state): return false
	if id==QINGHE and key=="invite" and "shop" in story(state,PRESCRIPTION).done:
		if scene_ready(state,PRESCRIPTION,"report") or scene_ready(state,PRESCRIPTION,"followup"): return false
	if id==SHEN and key=="revisit" and WorldCalendar.current_day(state.calendar)<=saved.updated_at: return false
	var scene: Dictionary = data.quests[id].scenes[key]
	if scene.has("on_return_flag") and not state.narrative.flags.get(scene.on_return_flag,false): return false
	if id in CHARACTERS and not saved.outing_started and outing_blocked(state,id): return false
	if id==NAME and outing_blocked(state,NAME): return false
	if data.quests[id].scenes[key].get("completion_receipt",false) and state.has_reward(data.quests[id].completion_reward.id): return false
	for req: String in data.quests[id].scenes[key].requires:
		if req not in saved.done: return false
	return true

static func _followup_due(state: MapLoadoutState) -> bool:
	var saved := story(state,PRESCRIPTION)
	# The first line of the follow-up updates the save date, but cannot reopen the wait.
	return saved.active=="followup" or WorldCalendar.current_day(state.calendar)>saved.updated_at or state.narrative.flags.get(AMAO_RETURN,false)

static func clinic_letter_pending(state: MapLoadoutState) -> bool:
	return "letters" in QinglanDepartureQuest.story(state).done and CLINIC_LETTER not in state.narrative.npcs.get("base.npc.suqinghe",{}).get("done",[])

# Reserve the first visit for Qinghe. If the reunion is underway, let it finish.
static func _clinic_reunion_clear(state: MapLoadoutState, within_visit := false) -> bool:
	if "registration" not in QinglanDepartureQuest.story(state).done: return true
	if "letters" in QinglanDepartureQuest.story(state).done: return not clinic_letter_pending(state)
	var npc: Dictionary = state.narrative.npcs.get("base.npc.suqinghe",{})
	if CLINIC_RETURN in npc.get("done",[]): return true
	if npc.get("seen",{}).has(CLINIC_RETURN): return false
	if state.narrative.flags.get(QINGHE_MET,false): return true
	# "visit" marks the clinic as soon as its window opens, before choosing a topic.
	return not within_visit and state.narrative.flags.get("base.story.suqinghe.return_visit",false)

static func clinic_topic(state: MapLoadoutState) -> Dictionary:
	var invite: Dictionary = data.quests[PRESCRIPTION].scenes.invite
	if state.map_location!=invite.location or not scene_ready(state,PRESCRIPTION,"invite"): return {}
	if not _clinic_reunion_clear(state,true): return {}
	var saved := story(state,PRESCRIPTION)
	if not saved.active.is_empty() and not saved.deferred: return {}
	return {"id":PRESCRIPTION,"label":invite.resume_label if saved.deferred else invite.topic_label,"new":not saved.deferred}

static func chess_chat_ready(state: MapLoadoutState, library: NpcDialogueLibrary) -> bool:
	if library.definition.id!=HomecomingQuest.MOTHER or not scene_ready(state,CHESS,"door"): return false
	var npc: Dictionary = state.narrative.npcs.get(HomecomingQuest.MOTHER,{})
	if npc.is_empty() or not DialogueJournal.welcome_finished(state.narrative,library): return false
	var pending := DialogueJournal.next_segment(state.narrative,library,"chat",state.map_visited,WorldCalendar.current_day(state.calendar))
	# Let an interrupted conversation, practice advice or the family meal finish first.
	return not npc.seen.has(pending) and not pending.begins_with("base.dialogue.mother.practice_") and pending!="base.dialogue.mother.home_meal"

static func counter_topic(state: MapLoadoutState) -> Dictionary:
	var def: Dictionary = data.quests[BOAT]
	if state.map_location!=def.scenes.invite.location or not scene_ready(state,BOAT,"invite"): return {}
	var saved := story(state,BOAT)
	if not saved.active.is_empty() and not saved.deferred: return {}
	return {"id":BOAT,"label":def.topic_label,"new":not saved.deferred}

static func interaction(state: MapLoadoutState, map_id: String, point: String, clicked := false) -> Dictionary:
	var loc := {"map_id":map_id,"point_id":point}
	# Resume a persisted receipt before starting any other local side story.
	for id: String in IDS:
		var saved := story(state,id)
		if saved.active.is_empty() or saved.location!=loc or (saved.deferred and not clicked): continue
		if saved.deferred and data.quests[id].scenes[saved.active].get("topic_only",false): continue
		if saved.deferred and id==QINGHE and not scene_ready(state,id,saved.active): continue
		if (id==NAME or id in CHARACTERS) and outing_blocked(state,id): continue
		return {"id":id,"scene":saved.active}
	for id: String in IDS:
		if not story(state,id).active.is_empty(): continue
		for key: String in data.quests[id].scenes:
			var scene: Dictionary = data.quests[id].scenes[key]
			if id==SPRING and key=="shadow": continue # Only the R39 checkpoint starts this scene.
			if scene.has("arch_route"): continue # The west end is a destination, not a trigger.
			if scene.location!=loc or scene.get("topic_only",false) or (not clicked and (scene.get("optional",false) or scene.get("manual",false))): continue
			if scene_ready(state,id,key): return {"id":id,"scene":key}
	return {}

static func marker_points(state: MapLoadoutState, map_id: String) -> Array[String]:
	var points: Array[String] = []
	for id: String in IDS:
		if id in [CHESS,BRIDGE]: continue
		if id==SPRING:
			if map_id==Ali.MAP:
				var target := Ali.target(state)
				if not target.is_empty(): points.append(target)
			continue
		var saved := story(state,id)
		if id in [PRESCRIPTION,QINGHE] and saved.deferred and not scene_ready(state,id,"invite"): continue
		if (id==NAME or id in CHARACTERS) and outing_blocked(state,id): continue
		for key: String in data.quests[id].scenes:
			var scene: Dictionary = data.quests[id].scenes[key]
			if scene.location.map_id!=map_id or scene.get("optional",false): continue
			if (saved.active==key or (saved.active.is_empty() and scene_ready(state,id,key))) and scene.location.point_id not in points: points.append(scene.location.point_id)
	return points

static func event(id: String, key: String, unmet := false, sponsored := false, variant := "") -> Dictionary:
	var result: Dictionary = data.quests[id].scenes[key].duplicate(true)
	if not variant.is_empty():
		var alternate: Dictionary = result.variants[variant]
		if result.has("choice_keys"):
			# Insert the reply before the common ending, including its gender overrides.
			var at := int(result.choice_line)+1
			for field in ["lines","line_speakers"]:
				result[field] = result[field].slice(0,at)+alternate[field]+result[field].slice(at)
			if result.has("transfer"): result.transfer.line += alternate.lines.size()
			if result.has("female_lines"):
				var shifted := {}
				for index: String in result.female_lines:
					shifted[str(int(index)+alternate.lines.size()) if int(index)>=at else index] = result.female_lines[index]
				result.female_lines = shifted
		elif alternate.has("prompt"):
			result.lines[result.choice_line] = alternate.prompt
			if alternate.has("illustration"): result.illustration = alternate.illustration
			if alternate.has("defer_lines"): result.defer_lines = alternate.defer_lines
			if alternate.has("defer_speakers"): result.defer_speakers = alternate.defer_speakers
		elif alternate.has("line_overrides"):
			for line: String in alternate.line_overrides:
				result.lines[int(line)] = alternate.line_overrides[line]
		else: result.merge(alternate,true)
	if sponsored:
		result.lines = result.shortfall_lines
		result.line_speakers = result.shortfall_speakers
		if result.get("illustration",{}).has("shortfall_start_line"):
			result.illustration.start_line = result.illustration.shortfall_start_line
	elif unmet:
		result.lines = result.unmet_lines
		result.line_speakers = result.unmet_speakers
	result.merge({"id":PREFIX+id.get_slice(".",2)+"."+key,"type":"dialogue","speaker_id":"base.map_player.chen_yu","presentation":data.presentation.duplicate(true),"speakers":data.speakers.duplicate(true)})
	return result

# A failed first write may show the intended opening, never an unrelated default.
static func opening_event(state: MapLoadoutState, id: String, key: String) -> Dictionary:
	var scene: Dictionary = data.quests[id].scenes.get(key,{})
	if scene.is_empty() or not story(state,id).active.is_empty() or state.map_location!=_start_location(scene) or not scene_ready(state,id,key): return {}
	var result := event(id,key,scene.has("unmet_lines") and not xu_known(state),false,_variant(state,id,key))
	Memories.apply(result,Memories.select(scene,state.narrative))
	return result

static func current_event(state: MapLoadoutState, id: String) -> Dictionary:
	var saved := story(state,id)
	var result := event(id,saved.active,saved.unmet,saved.active in saved.sponsored_transfers,saved.variant)
	Memories.apply(result,saved.get("memories",[]))
	if id==FOX and saved.active=="settle": FoxReturn.settlement(result,data.quests[id],saved)
	if id==SPRING: Ali.adapt(result,saved,state)
	if id==SHEN and saved.get("uses_notes",false):
		for index: String in result.get("notes_lines",{}):
			result.lines[int(index)] = result.notes_lines[index]
			result.female_lines.erase(index)
	return result

const MISSING_PARCEL := "请将家中的包袱放回行囊，再交给明川。"

static func missing_parcel(state: MapLoadoutState, id: String) -> bool:
	if id!=PARCEL: return false
	var saved := story(state,id)
	return saved.active=="deliver" and "deliver" not in saved.transfers and parcel_unit(state).is_empty()

static func parcel_unit(state: MapLoadoutState) -> String:
	for entry: Dictionary in state.storage.entries():
		if entry.item_id==data.quests[PARCEL].item_id and not entry.units.is_empty(): return str(entry.units[0].id)
	return ""

# An earlier handover and the final thanks can share one scene. Check the
# resolved lines (including inserted replies) before distinguishing the two.
static func completion_offer(id: String, saved: Dictionary, scene: Dictionary) -> bool:
	if saved.line!=scene.lines.size()-1: return false
	if scene.has("transfer") and saved.active not in saved.transfers: return false
	var def: Dictionary = data.quests[id]
	if saved.active==def.final: return completion_experience(id)>0 or def.has("completion_reward")
	return scene.get("completion_receipt",false) and def.has("completion_reward") and def.final in saved.done

static func transfer_kind(state: MapLoadoutState, id: String) -> String:
	var saved := story(state,id)
	return data.quests[id].scenes.get(saved.active,{}).get("transfer",{}).get("kind","")

static func reward_record(state: MapLoadoutState, id: String) -> Dictionary:
	var kind := transfer_kind(state,id)
	var result: Dictionary
	if kind in ["grant_item","take_item"]: result = state.records[data.quests[id].item_id].duplicate(true)
	else: result = MapGatheringRewards.record_for(state.records,MapGatheringRewards.SPIRIT_STONE_ID).duplicate(true)
	var transfer: Dictionary = data.quests[id].scenes[story(state,id).active].transfer
	result.quantity = int(transfer.get("quantity",1))
	return result

static func _finish(state: MapLoadoutState, id: String) -> void:
	var saved := story(state,id)
	var key: String = saved.active
	if id==BRIDGE and key=="platform":
		saved.accepted_location = data.quests[id].accepted_location
		saved.accepted_at = WorldCalendar.current_day(state.calendar)
	if id==BRIDGE and key==data.quests[id].final:
		DialogueConditions.apply_facts(state.narrative,[BRIDGE_FINISHED])
	# Only a confirmed ending credits experience and recruits in the same save.
	if key==data.quests[id].final and key not in saved.done:
		CultivationGrowth.award_experience(state.growth,completion_experience(id))
		if id==FOX:
			FoxReturn.Roster.recruit(state.narrative,data.quests[id].companion_id)
			state.companion_growth = MapLoadoutState.CompanionGrowth.normalized(state.companion_growth, state.narrative)
	saved.done.append(key)
	if id==FOX and key=="home" and QinglanDepartureQuest.before_transformation(state):
		# Persist the post-recruitment dialogue together with the party and XP.
		var journey := QinglanDepartureQuest.story(state)
		journey.active = "fox_basket"
		journey.location = state.map_location.duplicate()
		journey.updated_at = WorldCalendar.current_day(state.calendar)
	if id==MARKS:
		for mark: String in data.quests[id].marks:
			if data.quests[id].marks[mark].scene==key:
				saved.records[mark] = {"status":"observed","observed_at":WorldCalendar.current_day(state.calendar)}
		if key=="explain":
			saved.records.landing.status = "interpreted"
			state.narrative.flags[XU_KNOWN] = true
		if key=="compile":
			for mark: String in saved.records: saved.records[mark].status = "interpreted"
			state.narrative.flags[data.quests[id].completion_unlock] = true
	if id==NAME and key=="confront": state.narrative.flags["base.story.luxingyuan.name_known"] = true
	saved.active = ""
	saved.line = 0
	saved.location = {}
	saved.reward_pending = false
	saved.unmet = false
	saved.variant = ""
	saved.erase("memories")
	saved.deferred = false

static func command(state: MapLoadoutState, path: String, id: String, action: String, key := "", departure := {}) -> String:
	if id not in IDS: return "未知支线。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	next.storage_capacity_rules = state.storage_capacity_rules.duplicate(true)
	var saved := story(next,id)
	var def: Dictionary = data.quests[id]
	var finishing_scene: String = saved.active
	if (id==NAME or id in CHARACTERS) and outing_blocked(next,id):
		return "请先结束这次同行。"
	if action=="begin" and id==BRIDGE and key=="arch" and saved.has("approaching_crest"):
		if next.map_location!=saved.location: return "请回到拱桥继续。"
		saved.erase("approaching_crest")
	elif action=="begin":
		if not saved.active.is_empty():
			if saved.active!=key or saved.location!=next.map_location: return "请先完成当前对白。"
			if not saved.deferred: return ""
			saved.deferred = false
			if id==FOX:
				if key=="settle": FoxReturn.revisit(saved,WorldCalendar.current_day(next.calendar))
				else:
					saved.variant = "again"
					saved.line = 0
			if id in [GRAIN,BOAT,PRESCRIPTION]: saved.variant = "again"
			if id==SHEN: saved.variant = "later" if saved.variant in ["again","later"] else "again"
		if not def.scenes.has(key) or next.map_location!=_start_location(def.scenes[key]) or not scene_ready(next,id,key): return "当前地点或进度不能开始这段对白。"
		saved.active = key
		saved.location = next.map_location.duplicate(true)
		saved.unmet = def.scenes[key].has("unmet_lines") and not xu_known(next)
		if finishing_scene.is_empty():
			saved.variant = _variant(next,id,key)
			var memories := Memories.select(def.scenes[key],next.narrative)
			if not memories.is_empty(): saved.memories = memories
		if id==SPRING and key=="shadow":
			if departure.is_empty(): return "请从潭心青石往回走。"
			saved.departure = Ali.departure_delta(state,departure)
		if id==SPRING and key=="array" and saved.line==0 and next.narrative.flags.get(Ali.SEEN,false):
			saved.line = 1
		if saved.accepted_location.is_empty() and not (id==BRIDGE and key=="platform"):
			saved.accepted_location = def.accepted_location
			saved.accepted_at = WorldCalendar.current_day(next.calendar)
	elif action=="reply":
		if saved.location!=next.map_location or saved.active.is_empty() or saved.line!=def.scenes[saved.active].get("reply_line",-1): return "当前没有待接的话。"
		saved.line += 1
	elif action=="choose":
		if not choosing(next,id) or saved.location!=next.map_location or key not in def.scenes[saved.active].get("choice_keys",[]): return "当前没有这项选择。"
		saved.variant = key
		saved.line += 1
	elif action in ["agree","defer"]:
		if not choosing(next,id) or saved.location!=next.map_location: return "当前没有待回应的邀约。"
		if id==SPRING:
			if action=="defer":
				saved.asked = true
				saved.deferred = true
			else: saved.line += 1
		elif id==FOX and saved.active=="settle":
			FoxReturn.choose(next,saved,def,action=="agree")
		elif saved.active!="invite": return "当前没有待回应的邀约。"
		elif action=="defer": saved.deferred = true
		elif id==PRESCRIPTION and saved.variant=="again":
			# A Mao is already at the shop. Qinghe renews the offer alone.
			saved.accepted_at = WorldCalendar.current_day(next.calendar)
			_finish(next,id)
		elif def.scenes.invite.has("agree_scene"):
			# Commit acceptance, the book version and the next line in one save.
			_finish(next,id)
			saved.active = def.scenes.invite.agree_scene
			saved.location = next.map_location.duplicate(true)
			saved.accepted_at = WorldCalendar.current_day(next.calendar)
			saved.uses_notes = not QinglanDepartureQuest.has_guide_book(next)
		else:
			if id in CHARACTERS:
				saved.outing_started = true
				if id==BOAT: saved.accepted_at = WorldCalendar.current_day(next.calendar)
			else: saved.accepted_at = WorldCalendar.current_day(next.calendar)
			saved.deferred = false
			saved.line += 1
	elif action in ["advance","accept"]:
		if saved.active.is_empty(): return ""
		if next.map_location!=saved.location: return "请回到交谈地点继续。"
		var scene: Dictionary = current_event(next,id)
		var transfer: Dictionary = scene.get("transfer",{})
		if action=="advance":
			if id==BRIDGE and crossing_door(next): return "请与阿璃一起穿过石门。"
			if id==BRIDGE and saved.has("approaching_crest"): return "请先走到桥心。"
			if saved.line==scene.get("reply_line",-1): return "请先接话。"
			if saved.deferred or choosing(next,id): return "请先回应邀约。"
			if saved.reward_pending: return ""
			if id==SPRING:
				if Ali.battle_ready(next) or Ali.crossing(next): return "请先完成剧情战斗或传送。"
				if saved.active=="form" and saved.line==scene.name_line:
					DialogueConditions.apply_facts(next.narrative,[Ali.Roster.HUMAN])
			DialogueConditions.apply_facts(next.narrative,scene.get("facts_after",{}).get(str(saved.line),[]))
			if not transfer.is_empty() and saved.line==transfer.line and saved.active not in saved.transfers:
				saved.reward_pending = true
			elif saved.line+1<scene.lines.size():
				saved.line += 1
				if scene.has("arch_route") and saved.location.point_id==GARDEN_ENTRY and saved.line==scene.arch_route.crest_line:
					saved.approaching_crest = true
			elif completion_offer(id,saved,scene):
				if def.has("completion_reward") and not next.can_credit_stones(int(def.completion_reward.quantity)): return "灵石数额超出存档可记录的范围。"
				saved.reward_pending = true
			elif id!=FOX or saved.active!="settle" or not FoxReturn.continue_settlement(saved):
				_finish(next,id)
		elif not saved.reward_pending: return ""
		elif completion_offer(id,saved,scene):
			if def.has("completion_reward"):
				var reward_error := next.add_reward(def.completion_reward)
				if not reward_error.is_empty(): return reward_error
			_finish(next,id)
		else:
			match transfer.kind:
				"grant_item":
					if id in [GRAIN,SPRING] and next.reward_conflicts(def.item_reward):
						return next.records[def.item_reward.item_id].name+"领取记录不符。按 Esc 可改读存档。"
					var error := next.add_reward(def.item_reward)
					if not error.is_empty(): return error
				"take_item":
					var unit := parcel_unit(next)
					if unit.is_empty(): return MISSING_PARCEL
					var snapshot := next.snapshot()
					snapshot.owned_units.erase(unit)
					var error := next.restore(snapshot)
					if not error.is_empty(): return error
				"grant_coins":
					if not next.can_credit_stones(int(transfer.quantity)): return "灵石数额超出存档可记录的范围。"
					next.spirit_stones += int(transfer.quantity)
				"spend_coins":
					if next.spirit_stones<int(transfer.quantity):
						if not scene.has("shortfall_lines"): return "灵石不足。"
						saved.sponsored_transfers.append(saved.active)
					else: next.spirit_stones -= int(transfer.quantity)
			saved = story(next,id)
			saved.transfers.append(saved.active)
			saved.reward_pending = false
			if saved.line+1<current_event(next,id).lines.size(): saved.line += 1
			else: _finish(next,id)
	else: return "未知支线指令。"
	# An optional return must not move the completion date or re-lock itself.
	if id!=SHEN or not completed(state,id):
		story(next,id).updated_at = WorldCalendar.current_day(next.calendar)
	# Reject impossible transitions before either working save or quick save is replaced.
	if id in [BRIDGE,FOX,SPRING] and accepted(next,id) and not accepted(state,id) and QinglanDepartureQuest.ID not in state.quest_tracking.ids:
		next.quest_tracking = {"ids":[id],"shown":true}
	if not valid(id,story(next,id)) or not valid_companions(next.quests): return "任务进度无效，原存档已保留。"
	if id==QINGHE and "registration" in QinglanDepartureQuest.story(next).done:
		DialogueConditions.apply_facts(next.narrative,[QINGHE_MET])
	next.quest_tracking = QuestTracking.normalized(next.quest_tracking,QuestTracking.entries(next))
	preload("res://scripts/quests/growth_chronicles.gd").record_new(state.quests, state.narrative, next.quests, next.narrative, next.calendar)
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	# Keep the pool departure slot through the ambush and the immediate return dialogue.
	var preserve_departure := id==SPRING and (key if action=="begin" else finishing_scene) in ["shadow","mirror","vision"]
	if error.is_empty() and not preserve_departure:
		preload("res://scripts/entry/save_checkpoints.gd").after_action(next,path,"mountain_side_story")
	return error

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var id: String = MARKS if presentation.id==JOURNAL else presentation.id
	var saved := story(state,id)
	var def: Dictionary = data.quests[id]
	result.merge(saved,true)
	result.people = def.people.duplicate(true)
	if id==FOX and "search" in saved.done: result.people.append_array(def.revealed_people.duplicate(true))
	if id==NAME and "confront" not in saved.done and not state.narrative.flags.get("base.story.luxingyuan.name_known",false):
		for person: Dictionary in result.people:
			if person.get("id","")=="base.npc.luxingyuan":
				person.name = data.speakers["base.npc.luxingyuan.unknown"].name
	result.rewards = def.rewards.duplicate(true)
	result.objectives = []
	result.has_locked_next = false
	if presentation.id==JOURNAL:
		result.stage_id = "ongoing"
		result.rewards = []
		var interpreted := 0
		# Keep the first volume in the same order after JSON key sorting.
		for mark: String in def.marks:
			if not saved.records.has(mark): continue
			var record: Dictionary = def.marks[mark]
			var decoded: bool = saved.records[mark].status=="interpreted"
			if decoded: interpreted += 1
			var note: String = record.title+"："+(record.meaning if decoded else "已描摹，含义待辨。")+"\n图形："+record.shape+"；参照："+record.environment+("\n路线："+record.route_text+"\n依据："+record.source if decoded else "")
			var row := {"id":mark,"text":note,"completed":decoded,"show_count":false,"targets":[]}
			if mark=="landing": row.illustration = def.record_art.notes
			result.objectives.append(row)
		result.introductions = {"ongoing":"已记录%d处，已解读%d处。\n青岚海岸的首卷已整理好。今后行经别处，继续留心新的刻痕，向熟悉当地道路的人请教。"%[saved.records.size(),interpreted]}
		result.objectives.append({"id":"explore","text":"留心各地的新刻痕，\n记录并请教当地人","completed":false,"show_count":false,"targets":[],"illustration":def.record_art.journal})
	else:
		result.stage_id = "completed" if completed(state,id) else "active"
		if id==SPRING: Ali.objectives(state,result)
		for key: String in ([] if id==SPRING else def.scenes):
			var scene: Dictionary = def.scenes[key]
			if scene.get("optional",false) or scene.get("hide_objective",false): continue
			if scene.get("completion_receipt",false) and (not completed(state,id) or state.has_reward(def.completion_reward.id)): continue
			if id==FOX and key=="settle" and not FoxReturn.payment_visible(saved,def):
				result.has_locked_next = true
				continue
			if key not in saved.done and not (id==BRIDGE and key=="door") and not scene_ready(state,id,key):
				result.has_locked_next = true
				continue
			var done: bool = key in saved.done
			if id==BRIDGE and key=="bloom": done = "memory" in saved.done
			var row := {"id":key,"text":scene.objective,"completed":done,"show_count":false,"targets":[] if id in [SHEN,CHESS] else [scene.location.duplicate(true)]}
			if scene.get("story_target",false): row.targets[0].story_target = true
			if id==MARKS and key=="intro" and saved.records.size()==3: row.illustration = def.record_art.notes
			if id==MARKS and key=="compile" and key in saved.done: row.illustration = def.record_art.journal
			result.objectives.append(row)
		if id==BRIDGE and door_open(state):
			result.summary = def.revived_summary if garden_revived(state) else def.garden_summary
			if "memory" in saved.done: result.summary = def.pavilion_summary
			if "pavilion" in saved.done: result.summary = def.welcome_summary
			if completed(state,id): result.summary = result.introductions.completed
		if id==PRESCRIPTION and "shop" in saved.done and not completed(state,id):
			var waiting := ""
			if "report" in saved.done and not _followup_due(state): waiting = def.waiting_text
			elif RiverQuest.doctor_away(state) or outing_away(state,QINGHE): waiting = def.away_text
			elif not _clinic_reunion_clear(state): waiting = def.reunion_text
			if not waiting.is_empty():
				result.has_locked_next = false
				result.objectives.append({"id":"waiting","text":waiting,"completed":false,"show_count":false,"targets":[]})
		if id==NAME and accepted(state,id) and result.stage_id!="completed" and outing_blocked(state,NAME):
			# Follow the real next stop, even when the companion still needs to visit the tree.
			var companion: String = CHARACTERS.filter(func(other: String): return outing_away(state,other)).front()
			var outing: Dictionary = data.quests[companion]
			for step: String in outing.scenes:
				if not scene_ready(state,companion,step): continue
				var stop: Dictionary = outing.scenes[step]
				result.objectives.append({"id":"finish_outing","text":outing.name_wait,"completed":false,"show_count":false,"targets":[stop.location.duplicate(true)]})
				break
		if id==SHEN and result.stage_id=="completed":
			if saved.uses_notes: result.introductions.completed = def.notes_summary
			result.summary = result.introductions.completed
		if id in [PARCEL,NAME,MARKS,QINGHE,BOAT,CHESS,PRESCRIPTION,FOX,SPRING] and result.stage_id=="completed":
			result.summary = def.get("completed_summary",result.introductions.get("completed",def.get("completed_text",def.summary)))
		if id==GRAIN:
			if "observe" in saved.done: result.introductions.active = result.introductions.observed
		elif not completed(state,id):
			var pending: Array[String] = []
			for row: Dictionary in result.objectives:
				if not row.completed: pending.append(row.text)
			var intro: String = result.summary if id==BRIDGE else def.summary
			if id==FOX and ("settle" in saved.done or saved.deferred or saved.get("payment_step","").begins_with("revisit.")):
				intro = def.home_summary if "settle" in saved.done else def.waiting_summary
				result.summary = intro
			if id==PARCEL and "meet" in saved.done:
				intro = def.get("parcel_summary" if "parcel" in saved.transfers else "report_summary",def.summary)
				result.summary = intro
			if id==NAME and "confront" in saved.done:
				intro = def.get("snacks_summary",def.summary)
				result.summary = intro
			if id==PRESCRIPTION and "shop" in saved.done:
				intro = def.report_summary if "report" in saved.done else def.shop_summary
				result.summary = intro
				if "report" in saved.done and not _followup_due(state): pending.clear()
			if id==QINGHE and "gate" in QinglanDepartureQuest.story(state).done:
				intro = def.returned_summary
				result.summary = intro
			result.introductions.active = intro if pending.is_empty() else intro+"\n\n当前："+"；".join(pending)
	var map_id := "base.map.quyu.qingshizhen" if id in CHARACTERS or id==NAME else "base.map.quyu.qinglanshandao"
	if id in [GRAIN,SHEN,PRESCRIPTION,FOX]: map_id = def.scenes.invite.location.map_id
	if id==CHESS: map_id = def.scenes.door.location.map_id
	if id==SPRING: map_id = Ali.SHRINE if "array" in saved.done else Ali.MAP
	if id==BRIDGE: map_id = GARDEN if door_open(state) else Ali.SHRINE
	for row: Dictionary in result.objectives:
		if not row.completed and not row.targets.is_empty():
			map_id = row.targets[0].map_id
			break
	result.location = QuestTracking.location_card(map_id,"",garden_card(state.quests) if map_id==GARDEN else {})
	return result
