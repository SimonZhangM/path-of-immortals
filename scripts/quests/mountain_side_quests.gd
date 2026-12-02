class_name MountainSideQuests
extends RefCounted
## Data-authored local stories. Cursor, receipts, money and records share one save.
const PARCEL := "quest.prologue.shanmenwaidebaofu"
const NAME := "quest.prologue.jielaidexianming"
const MARKS := "quest.prologue.chaohenjiuji"
const JOURNAL := "quest.exploration.shanhailiuhen"
const QINGHE := "quest.character.banriqingxian"
const YUNSHU := "quest.character.gushujiyuan"
const CHARACTERS := [QINGHE,YUNSHU]
const IDS := [PARCEL,NAME,MARKS,QINGHE,YUNSHU]
const PREFIX := "base.map_event.quest.mountain_sides."
const XU_KNOWN := "base.story.xuchanghai.name_known"
static var data: Dictionary = _load_data()

static func _load_data() -> Dictionary:
	var result: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/mountain_side_stories.json"))
	var outings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/character_outings.json"))
	result.quests.merge(outings.quests)
	result.speakers.merge(outings.speakers)
	return result

static func initial() -> Dictionary:
	return {"active":"","line":0,"location":{},"done":[],"transfers":[],"sponsored_transfers":[],"reward_pending":false,"unmet":false,"accepted_at":0,"updated_at":0,"accepted_location":"","records":{},"variant":"","deferred":false,"outing_started":false}

static func story(state: MapLoadoutState, id: String) -> Dictionary:
	return state.quests[id]

static func normalized(raw: Dictionary, id: String = "") -> Dictionary:
	var result := raw.duplicate(true)
	result.sponsored_transfers = result.get("sponsored_transfers", [])
	for key: String in ["variant","deferred","outing_started"]: result[key] = result.get(key,initial()[key])
	for key in ["line","accepted_at","updated_at"]: result[key] = int(result[key])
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
	var variant: Variant = raw.get("variant", "")
	if not variant is String or not raw.get("deferred",false) is bool or not raw.get("outing_started",false) is bool: return false
	if id not in CHARACTERS and (not variant.is_empty() or raw.get("deferred",false) or raw.get("outing_started",false)): return false
	if not variant.is_empty() and not def.scenes.get(raw.active,{}).get("variants",{}).has(variant): return false
	if raw.get("deferred",false) and (raw.active!="invite" or raw.get("outing_started",false)): return false
	if id in CHARACTERS:
		if not raw.done.is_empty() and not raw.get("outing_started",false): return false
		if raw.get("outing_started",false) and raw.accepted_location.is_empty(): return false
		if raw.active=="invite" and ((raw.line>def.scenes.invite.choice_line)!=raw.get("outing_started",false)): return false
	var sponsored: Variant = raw.get("sponsored_transfers", [])
	if not sponsored is Array: return false
	var sponsored_seen := {}
	for step: Variant in sponsored:
		if not step is String or sponsored_seen.has(step) or step not in raw.transfers: return false
		if not def.scenes.has(step) or not def.scenes[step].has("shortfall_lines"): return false
		sponsored_seen[step] = true
	if raw.accepted_location not in ["",def.accepted_location] and raw.accepted_location not in def.get("legacy_accepted_locations",[]): return false
	if raw.accepted_location.is_empty() and (not raw.done.is_empty() or not raw.transfers.is_empty() or not raw.active.is_empty()): return false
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
			if record.status=="interpreted" and ("explain" not in raw.done if mark=="landing" else "compile" not in raw.done): return false
		for mark: String in def.marks:
			if def.marks[mark].scene in raw.done and not raw.records.has(mark): return false
	if raw.active.is_empty(): return raw.line==0 and raw.location.is_empty() and not raw.reward_pending and not raw.unmet
	if not def.scenes.has(raw.active) or raw.active in raw.done: return false
	var scene: Dictionary = def.scenes[raw.active]
	if raw.location!=scene.location and raw.location not in scene.get("legacy_locations", []): return false
	if raw.unmet and not scene.has("unmet_lines"): return false
	var count: int = event(id,raw.active,raw.unmet,raw.active in sponsored,variant).lines.size()
	if raw.line>=count: return false
	for req: String in scene.requires:
		if req not in raw.done: return false
	var transfer: Dictionary = scene.get("transfer",{})
	if raw.reward_pending and (transfer.is_empty() or raw.line!=transfer.line or raw.active in raw.transfers): return false
	if not transfer.is_empty() and raw.line>transfer.line and raw.active not in raw.transfers: return false
	return true

static func configuration_error() -> String:
	for id: String in IDS:
		var def: Dictionary = data.quests[id]
		if not def.scenes.has(def.final): return "支线缺少结尾。"
		if def.has("completion_reward"):
			var reward: Dictionary = def.completion_reward
			if not str(reward.get("id","")).begins_with("base.map_reward.") or reward.get("item_id")!=MapGatheringRewards.SPIRIT_STONE_ID or not WorldCalendar.integer_between(reward.get("quantity"),1,10000): return "支线完成谢礼配置无效。"
		for key: String in def.scenes:
			var scene: Dictionary = def.scenes[key]
			if scene.has("continues_to"):
				if not def.scenes.has(scene.continues_to) or def.scenes[scene.continues_to].location!=scene.location or key not in def.scenes[scene.continues_to].requires: return "连续剧情配置无效。"
			if scene.has("choice_line") and not WorldCalendar.integer_between(scene.choice_line,0,scene.lines.size()-2): return "邀约选择位置无效。"
			for variant: String in scene.get("variants",{}):
				var alternate := event(id,key,false,false,variant)
				if alternate.lines.size()!=scene.lines.size() or alternate.line_speakers.size()!=scene.lines.size(): return "人物对白版本长度无效。"
			if not MapLoadoutState.valid_map_location(scene.location) or scene.location.is_empty(): return "支线地点无效。"
			for req: String in scene.requires:
				if not def.scenes.has(req): return "支线前置无效。"
			for variant: bool in [false,true] if scene.has("unmet_lines") else [false]:
				var ev := event(id,key,variant)
				if ev.lines.is_empty() or ev.lines.size()!=ev.line_speakers.size(): return "支线对白数量不匹配。"
				for i in ev.lines.size():
					if ev.lines[i].is_empty() or not data.speakers.has(ev.line_speakers[i]): return "支线说话人无效。"
			if scene.has("transfer"):
				if scene.transfer.kind not in ["grant_item","take_item","grant_coins","spend_coins"] or not WorldCalendar.integer_between(scene.transfer.line,0,scene.lines.size()-1): return "支线交付配置无效。"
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
	return not story(state,id).accepted_location.is_empty()

static func completed(state: MapLoadoutState, id: String) -> bool:
	return data.quests[id].final in story(state,id).done

static func dock_travel_unlocked(state: MapLoadoutState) -> bool:
	# Completion is authoritative, including saves made before the benefit existed.
	return completed(state,MARKS)

static func available(state: MapLoadoutState, id: String) -> bool:
	if accepted(state,id): return true
	match data.quests[id].gate:
		"town_farewells": return QinglanDepartureQuest.farewells_done(QinglanDepartureQuest.story(state))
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
	return ("help" in done and "snacks" not in done) or outing_away(state,YUNSHU)

static func outing_away(state: MapLoadoutState, id: String) -> bool:
	return story(state,id).get("outing_started",false) and not completed(state,id)

static func outing_blocked(state: MapLoadoutState, id: String) -> bool:
	for other: String in CHARACTERS:
		if other!=id and outing_away(state,other): return true
	return id in CHARACTERS and "help" in story(state,NAME).done and not completed(state,NAME)

static func choosing(state: MapLoadoutState, id: String) -> bool:
	var saved := story(state,id)
	return id in CHARACTERS and saved.active=="invite" and saved.line==data.quests[id].scenes.invite.choice_line and not saved.outing_started

static func _variant(state: MapLoadoutState, id: String, key: String) -> String:
	var variants: Dictionary = data.quests[id].scenes[key].get("variants",{})
	var done: Array = QinglanDepartureQuest.story(state).done
	if variants.has("returned") and "gate" in done:
		if variants.has("gate_visit") and "residence" not in done: return "gate_visit"
		return "returned"
	if id==YUNSHU and key=="invite":
		if "outpost" in done: return "late"
		if not state.narrative.flags.get(QinglanDepartureQuest.NAME_FLAG,false): return "unmet"
	return ""

static func scene_ready(state: MapLoadoutState, id: String, key: String) -> bool:
	var saved := story(state,id)
	if key in saved.done or not available(state,id): return false
	if id in CHARACTERS and not saved.outing_started and outing_blocked(state,id): return false
	if id==NAME and key=="help" and (outing_away(state,YUNSHU) or outing_away(state,QINGHE)): return false
	if data.quests[id].scenes[key].get("completion_receipt",false) and state.has_reward(data.quests[id].completion_reward.id): return false
	for req: String in data.quests[id].scenes[key].requires:
		if req not in saved.done: return false
	return true

static func interaction(state: MapLoadoutState, map_id: String, point: String, clicked := false) -> Dictionary:
	var loc := {"map_id":map_id,"point_id":point}
	# Resume a persisted receipt before starting any other local side story.
	for id: String in IDS:
		var saved := story(state,id)
		if not saved.active.is_empty() and saved.location==loc and (clicked or not saved.deferred) and not (id in CHARACTERS and not saved.outing_started and outing_blocked(state,id)): return {"id":id,"scene":saved.active}
	for id: String in IDS:
		if not story(state,id).active.is_empty(): continue
		for key: String in data.quests[id].scenes:
			var scene: Dictionary = data.quests[id].scenes[key]
			if scene.location!=loc or (scene.get("optional",false) and not clicked): continue
			if scene_ready(state,id,key): return {"id":id,"scene":key}
	return {}

static func marker_points(state: MapLoadoutState, map_id: String) -> Array[String]:
	var points: Array[String] = []
	for id: String in IDS:
		var saved := story(state,id)
		if id in CHARACTERS and not saved.outing_started and outing_blocked(state,id): continue
		for key: String in data.quests[id].scenes:
			var scene: Dictionary = data.quests[id].scenes[key]
			if scene.location.map_id!=map_id or scene.get("optional",false): continue
			if (saved.active==key or (saved.active.is_empty() and scene_ready(state,id,key))) and scene.location.point_id not in points: points.append(scene.location.point_id)
	return points

static func event(id: String, key: String, unmet := false, sponsored := false, variant := "") -> Dictionary:
	var result: Dictionary = data.quests[id].scenes[key].duplicate(true)
	if not variant.is_empty(): result.merge(result.variants[variant],true)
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

static func current_event(state: MapLoadoutState, id: String) -> Dictionary:
	var saved := story(state,id)
	return event(id,saved.active,saved.unmet,saved.active in saved.sponsored_transfers,saved.variant)

static func parcel_unit(state: MapLoadoutState) -> String:
	for entry: Dictionary in state.storage.entries():
		if entry.item_id==data.quests[PARCEL].item_id and not entry.units.is_empty(): return str(entry.units[0].id)
	return ""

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
	saved.done.append(key)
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
	saved.deferred = false

static func command(state: MapLoadoutState, path: String, id: String, action: String, key := "") -> String:
	if id not in IDS: return "未知支线。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	next.storage_capacity_rules = state.storage_capacity_rules.duplicate(true)
	var saved := story(next,id)
	var def: Dictionary = data.quests[id]
	var finishing_scene: String = saved.active
	if action=="begin":
		if not saved.active.is_empty():
			if saved.active!=key or saved.location!=next.map_location: return "请先完成当前对白。"
			if not saved.deferred: return ""
			if outing_blocked(next,id): return "先完成当前的同行，再来相约。"
			saved.deferred = false
			saved.variant = _variant(next,id,key)
		if not def.scenes.has(key) or next.map_location!=def.scenes[key].location or not scene_ready(next,id,key): return "当前地点或进度不能开始这段对白。"
		saved.active = key
		saved.location = next.map_location.duplicate(true)
		saved.unmet = def.scenes[key].has("unmet_lines") and not xu_known(next)
		saved.variant = _variant(next,id,key)
		if saved.accepted_location.is_empty():
			saved.accepted_location = def.accepted_location
			saved.accepted_at = WorldCalendar.current_day(next.calendar)
	elif action in ["agree","defer"]:
		if not choosing(next,id) or saved.location!=next.map_location: return "当前没有待回应的邀约。"
		if action=="defer": saved.deferred = true
		else:
			if outing_blocked(next,id): return "先完成当前的同行，再来相约。"
			saved.outing_started = true
			saved.deferred = false
			saved.line += 1
	elif action in ["advance","accept"]:
		if saved.active.is_empty(): return ""
		if next.map_location!=saved.location: return "请回到交谈地点继续。"
		var scene: Dictionary = def.scenes[saved.active]
		var transfer: Dictionary = scene.get("transfer",{})
		if action=="advance":
			if saved.deferred or choosing(next,id): return "请先回应邀约。"
			if saved.reward_pending: return ""
			DialogueConditions.apply_facts(next.narrative,scene.get("facts_after",{}).get(str(saved.line),[]))
			if not transfer.is_empty() and saved.line==transfer.line and saved.active not in saved.transfers:
				saved.reward_pending = true
			else:
				if saved.line+1<current_event(next,id).lines.size(): saved.line += 1
				else: _finish(next,id)
		else:
			if not saved.reward_pending: return ""
			match transfer.kind:
				"grant_item":
					var error := next.add_reward(def.item_reward)
					if not error.is_empty(): return error
				"take_item":
					var unit := parcel_unit(next)
					if unit.is_empty(): return "请将家中的包袱放回行囊，再交给明川。"
					var snapshot := next.snapshot()
					snapshot.owned_units.erase(unit)
					var error := next.restore(snapshot)
					if not error.is_empty(): return error
				"grant_coins":
					if next.spirit_stones>1000000000-int(transfer.quantity): return "灵石已达持有上限，暂不能收下谢礼。"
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
	# Commit the thanks together with the final dialogue step; failures publish neither.
	if action in ["advance","accept"] and story(next,id).active.is_empty() and completed(next,id) and def.has("completion_reward") and not next.has_reward(def.completion_reward.id) and (finishing_scene==def.final or def.scenes.get(finishing_scene,{}).get("completion_receipt",false)):
		if next.spirit_stones>1000000000-int(def.completion_reward.quantity): return "灵石已达持有上限，暂不能收下谢礼。"
		var reward_error := next.add_reward(def.completion_reward)
		if not reward_error.is_empty(): return reward_error
	story(next,id).updated_at = WorldCalendar.current_day(next.calendar)
	next.quest_tracking = QuestTracking.normalized(next.quest_tracking,QuestTracking.entries(next))
	preload("res://scripts/quests/growth_chronicles.gd").record_new(state.quests, state.narrative, next.quests, next.narrative, next.calendar)
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,path,"mountain_side_story")
	return error

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	var id: String = MARKS if presentation.id==JOURNAL else presentation.id
	var saved := story(state,id)
	var def: Dictionary = data.quests[id]
	result.merge(saved,true)
	result.people = def.people.duplicate(true)
	result.rewards = def.rewards.duplicate(true)
	result.objectives = []
	result.has_locked_next = false
	if presentation.id==JOURNAL:
		result.stage_id = "ongoing"
		result.rewards = []
		var interpreted := 0
		for mark: String in saved.records:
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
		for key: String in def.scenes:
			var scene: Dictionary = def.scenes[key]
			if scene.get("optional",false): continue
			if scene.get("completion_receipt",false) and (not completed(state,id) or state.has_reward(def.completion_reward.id)): continue
			if key not in saved.done and not scene_ready(state,id,key):
				result.has_locked_next = true
				continue
			var row := {"id":key,"text":scene.objective,"completed":key in saved.done,"show_count":false,"targets":[scene.location.duplicate(true)]}
			if id==MARKS and key=="intro" and saved.records.size()==3: row.illustration = def.record_art.notes
			if id==MARKS and key=="compile" and key in saved.done: row.illustration = def.record_art.journal
			result.objectives.append(row)
		if not completed(state,id):
			var pending: Array[String] = []
			for row: Dictionary in result.objectives:
				if not row.completed: pending.append(row.text)
			result.introductions.active = def.summary+"\n\n当前："+"；".join(pending)
			if id==QINGHE and "gate" in QinglanDepartureQuest.story(state).done:
				result.summary = def.returned_summary
				result.introductions.active = def.returned_summary+"\n\n当前："+"；".join(pending)
	var map_id := "base.map.quyu.qingshizhen" if id in CHARACTERS else "base.map.quyu.qinglanshandao"
	for row: Dictionary in result.objectives:
		if not row.completed and not row.targets.is_empty():
			map_id = row.targets[0].map_id
			break
	result.location = {"name":{"base.map.quyu.qingshizhen":"青石镇","base.map.quyu.baishacun":"白沙村","base.map.quyu.qinglanshandao":"青岚山道"}[map_id],"image":"res://assets/map-quyu-"+map_id.trim_prefix("base.map.quyu.")+".webp"}
	return result
