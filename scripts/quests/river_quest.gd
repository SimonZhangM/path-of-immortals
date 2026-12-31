class_name RiverQuest
extends RefCounted
## River/shrine story facts; all mutations use the loadout save transaction.
const ID := "quest.prologue.hewanfengxian"
const PREFIX := "base.map_event.quest.hewanfengxian."
const RIVER := "base.map.quyu.qingshihewan"
const SHRINE := "base.map.quyu.wumingjiuci"
const TOWN := "base.map.quyu.qingshizhen"
const CULTIVATION_UNLOCKED_FLAG := "base.story.hewanfengxian.cultivation_unlocked"
const FOX_BANDAGED_FLAG := "base.story.wumingjiuci.fox_bandaged"
const Illustration = preload("res://scripts/dialogue/dialogue_illustration.gd")
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/river_story.json"))

static func initial() -> Dictionary:
	return {"done":[],"active":"","line":0,"location":{},"reward_pending":false,"accepted_at":0,"updated_at":0,"accepted_location":"","parcels":{}}

static func story(state: MapLoadoutState) -> Dictionary:
	return state.quests[ID]

static func done(state: MapLoadoutState, id: String) -> bool:
	return id in story(state).done

static func recover_legacy_mirror(saved_quests: Dictionary, owned: Dictionary, grants: Dictionary, receipts: Dictionary) -> void:
	var saved: Dictionary = saved_quests.get(ID,{})
	var reward: Dictionary = data.scenes.mirror.reward
	if "mirror" not in saved.get("done",[]): return
	if owned.values().has(reward.item_id) or grants.has(reward.id) or saved.get("parcels",{}).has("mirror"): return
	if receipts.get("quest.mirror_item.v1",false): return
	owned["reward.%s.0" % reward.id] = reward.item_id
	grants[reward.id] = {"item_id":reward.item_id,"quantity":1}
	receipts["quest.mirror_item.v1"] = true

static func enabled(state: MapLoadoutState) -> bool:
	return state.quests[QuestState.ID].counts.deliver>0

static func training_notice_pending(state: MapLoadoutState) -> bool:
	return state.has_reward(data.scenes.gift_board.reward.id) and not state.narrative.flags.get(CULTIVATION_UNLOCKED_FLAG,false)

static func configuration_error() -> String:
	var xp_error := QuestState.experience_error(data.rewards)
	if not xp_error.is_empty(): return xp_error
	if data.get("quest_id")!=ID: return "河湾任务标识无效。"
	var north: Dictionary = data.get("hidden_north_branch", {})
	if not str(north.get("point_id", "")).begins_with(RIVER+".point.") or not str(north.get("route_id", "")).begins_with(RIVER+".route."):
		return "河湾北崖隐藏支路配置无效。"
	var cliff: Dictionary = data.get("west_cliff",{})
	if not str(cliff.get("point_id","")).begins_with(RIVER+".point.") or not str(cliff.get("route_id","")).begins_with(RIVER+".route.") or not cliff.get("required_skill_id") is String:
		return "河湾西崖通路配置无效。"
	var access: Dictionary = data.get("detour_access",{})
	if not access.get("points") is Array or not access.get("routes") is Array or access.points.size()!=4 or access.routes.size()!=3:
		return "河湾避兽岔路需要四个节点和三条路线。"
	if data.scenes.detour.point_id not in access.points or data.scenes.fox_release.point_id not in access.points:
		return "河湾避兽范围必须保留岔路与旧祠入口。"
	var path: Dictionary = data.scenes.get("washed_path",{})
	if path.get("map_id")!=RIVER or path.get("point_id")!=data.scenes.detour.point_id or path.get("to_point")!=data.scenes.fox_release.point_id or path.get("route_id") not in access.routes:
		return "河湾断路独白必须位于岔路前往旧祠的途中。"
	if not (path.get("progress") is float or path.get("progress") is int) or not (path.progress>0 and path.progress<1):
		return "河湾断路独白的路线位置无效。"
	if not data.get("training_notice") is String or data.training_notice.is_empty(): return "河湾修炼场所提示未配置。"
	for id: String in data.scenes:
		var entry: Dictionary = data.scenes[id]
		var sequence_error := Illustration.sequence_error(entry.get("illustration",{}),entry.lines.size())
		if not sequence_error.is_empty(): return sequence_error
		if entry.lines.is_empty() or entry.lines.size()!=entry.line_speakers.size(): return "河湾对白与说话人不匹配："+id
		var gender_error := DialogueJournal.female_lines_error(entry)
		if not gender_error.is_empty(): return gender_error
		if not MapLoadoutState.valid_map_location({"map_id":entry.map_id,"point_id":entry.point_id}): return "河湾剧情地点无效。"
		for i in entry.lines.size():
			if entry.lines[i].is_empty() or not data.speakers.has(entry.line_speakers[i]): return "河湾对白内容无效。"
		for required: String in entry.requires:
			if not data.scenes.has(required): return "河湾剧情前置不存在。"
		if entry.has("reward_after_line") and (not entry.has("reward") or not WorldCalendar.integer_between(entry.reward_after_line,0,entry.lines.size()-1)):
			return "河湾物品领取时机无效。"
		for choice: Dictionary in entry.get("choices",[]):
			if not data.scenes.has(choice.next_scene): return "河湾剧情选项目标不存在。"
	return ""

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary or not raw.get("done") is Array or not raw.get("active") is String: return false
	if not raw.get("reward_pending") is bool or not raw.get("location") is Dictionary or not raw.get("parcels") is Dictionary: return false
	if not raw.get("accepted_location") is String: return false
	for key in ["accepted_at","updated_at"]:
		if not WorldCalendar.integer_between(raw.get(key),0,WorldCalendar.MAX_DAY): return false
	if not WorldCalendar.integer_between(raw.get("line"),0,1000): return false
	raw = normalized(raw)
	var seen := {}
	for id: Variant in raw.done:
		if not id is String or not data.scenes.has(id) or seen.has(id): return false
		seen[id] = true
		for required: String in data.scenes[id].requires:
			if required not in raw.done: return false
	if raw.active.is_empty():
		if raw.line!=0 or raw.reward_pending or not raw.location.is_empty(): return false
	else:
		if not data.scenes.has(raw.active) or raw.line>=data.scenes[raw.active].lines.size(): return false
		if raw.active in raw.done and not data.scenes[raw.active].get("repeat",false): return false
		if not MapLoadoutState.valid_map_location(raw.location) or raw.location.is_empty(): return false
		var scene: Dictionary = data.scenes[raw.active]
		if raw.active=="washed_path" and "entrance" in raw.done: return false
		var legacy_traces: bool = raw.active=="traces" and raw.location.point_id==data.scenes.injured.point_id
		if raw.location.map_id!=scene.map_id or (not scene.get("any_point",false) and not legacy_traces and raw.location.point_id!=scene.point_id and raw.location.point_id not in scene.get("recovery_points",[])): return false
		for required: String in scene.requires:
			if required not in raw.done: return false
		if raw.reward_pending:
			if scene.has("reward"):
				# Old saves may already be awaiting this reward at the former last line.
				if raw.line<int(scene.get("reward_after_line",scene.lines.size()-1)): return false
			elif not scene.has("handover") or raw.line!=scene.lines.size()-1: return false
	for id: Variant in raw.parcels:
		if not data.scenes.has(id) or not data.scenes[id].has("reward") or raw.parcels[id]!=data.scenes[id].reward: return false
		if id not in raw.done and (raw.active!=id or raw.reward_pending or raw.line<=int(data.scenes[id].get("reward_after_line",data.scenes[id].lines.size()-1))): return false
	return true

static func normalized(raw: Dictionary) -> Dictionary:
	var saved := raw.duplicate(true)
	if saved.active == "entrance" and saved.location.get("map_id") == SHRINE:
		saved.location = MapLoadoutState.normalized_map_location(saved.location)
	# The pre-existing gate warning uses the same two lines; preserve its cursor.
	if saved.active=="blocked_exit" and "root" in saved.done and "mirror" not in saved.done and "courtyard_check" not in saved.done:
		saved.active = "courtyard_check"
	# Grandfather an already started/completed mirror scene across the new gate visit.
	if (saved.active=="mirror" or "mirror" in saved.done) and "courtyard_check" not in saved.done:
		saved.done.append("courtyard_check")
	# Only an unfinished old gate conversation is still inside the shrine.
	if saved.active=="beasts_gone" and "fox_rescue" not in saved.done and "beasts_gone" not in saved.done:
		saved.active = "fox_reminder" if "fox_notice" in saved.done else "fox_call"
		saved.line = 0
	# A clinic handover left open by the previous version is superseded by
	# the new river timing. Keep its inventory and existing completed facts.
	if saved.active not in ["return_jade","jade_missing"] or "clinic_arrival" not in saved.done:
		return saved
	var clinic: Dictionary = data.scenes.clinic_arrival
	if saved.location!={"map_id":clinic.map_id,"point_id":clinic.point_id}:
		return saved
	var last_line := 1 if saved.active=="return_jade" else 0
	if not WorldCalendar.integer_between(saved.line,0,last_line):
		return saved
	if saved.reward_pending and (saved.active!="return_jade" or saved.line!=last_line):
		return saved
	saved.active = ""
	saved.line = 0
	saved.location = {}
	saved.reward_pending = false
	return saved

static func picture_page(saved: Dictionary) -> int:
	if saved.active.is_empty(): return -1
	return Illustration.page_at(data.scenes[saved.active].get("illustration",{}),int(saved.line))

static func event(id: String, state: MapLoadoutState = null) -> Dictionary:
	var result: Dictionary = data.scenes[id].duplicate(true)
	if id=="detour" and state!=null and not state.map_visited.get(SHRINE,[]).is_empty():
		result.lines[3] = data.scenes.detour.visited_line
	if id=="fox_choice" and state!=null and done(state,"fox_leave"):
		result.lines[0] = result.visited_line
	if id=="fox_release" and state!=null and state.narrative.flags.get(FOX_BANDAGED_FLAG,false):
		result.lines[2] = result.bandaged_line
	result.merge({"id":PREFIX+id,"type":"dialogue","speaker_id":"base.map_player.chen_yu","presentation":data.presentation.duplicate(true),"speakers":data.speakers.duplicate(true)})
	if result.has("illustration"): result.presentation.illustration = result.illustration
	return result

static func allowed(state: MapLoadoutState, id: String) -> bool:
	return MapEventRegistry.story_allowed(state,data.scenes[id].point_id) and _stage_allowed(state,id)

static func _stage_allowed(state: MapLoadoutState, id: String) -> bool:
	var entry: Dictionary = data.scenes[id]
	if id in ["array","array_again"] and MountainSideQuests.Ali.has_landed(state): return false
	if id in ["stone_door","stone_door_again"] and MountainSideQuests.accepted(state,MountainSideQuests.BRIDGE): return false
	if id=="invite_doctor" and not done(state,"return_jade"): return false
	if id=="root_discovery" and done(state,"root"): return false
	# Keep legacy completed gates valid without inventing a rescue in old saves.
	if id=="beasts_gone" and not done(state,"fox_rescue"): return false
	if not entry.get("optional",false) and not enabled(state): return false
	if done(state,id) and not entry.get("repeat",false): return false
	for required: String in entry.requires:
		if not done(state,required): return false
	for completed: String in entry.get("skip_after",[]):
		if done(state,completed): return false
	if entry.has("requires_receipt") and not state.has_reward(entry.requires_receipt): return false
	for receipt: String in entry.get("requires_receipts",[]):
		if not state.has_reward(receipt): return false
	return true

static func _fox_prompt(state: MapLoadoutState) -> String:
	for id in ["fox_call","fox_reminder"]:
		if _stage_allowed(state,id): return id
	return ""

static func arrival(state: MapLoadoutState, map_id: String, point_id: String, manual := false, arrived := false) -> String:
	if not MapEventRegistry.story_allowed(state,point_id): return ""
	var saved := story(state)
	if not saved.active.is_empty():
		return saved.active if saved.location=={"map_id":map_id,"point_id":point_id} else ""
	# Entry is recovered at the actual saved point too, including pre-feature saves.
	if point_id==MountainSideQuests.Ali.LANDING and MountainSideQuests.Ali.has_landed(state): return ""
	if map_id==SHRINE and _stage_allowed(state,"entrance"): return "entrance"
	if map_id==SHRINE and point_id==data.scenes.beasts_gone.point_id:
		var prompt := _fox_prompt(state)
		if not prompt.is_empty(): return prompt
	if map_id==RIVER and _stage_allowed(state,"blood_herb") and not done(state,"root") and item_count(state,"base.material.zhixuecao")>0: return "blood_herb"
	for id in ["traces","injured","detour","root_discovery","courtyard_check","mirror","beasts_gone","fox_release","fox_notice","array","wood_door","stone_door","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","gift_board","closing"]:
		var entry: Dictionary = data.scenes[id]
		if entry.map_id==map_id and (entry.point_id==point_id or point_id in entry.get("recovery_points",[])) and _stage_allowed(state,id):
			if id=="medicine" and not has_medicine(state): return "medicine_missing"
			if id=="return_jade" and bag_count(state,"base.map_item.warm_jade")==0: return "jade_missing"
			return id
	if manual and map_id==TOWN and point_id==data.scenes.invite_doctor.point_id and doctor_away(state) and not done(state,"pickup"):
		return "doctor_away"
	# A legacy save already at the temple must still read the path observation.
	if enabled(state) and map_id==RIVER and point_id==data.scenes.injured.point_id and not done(state,"traces"): return "traces"
	if map_id==SHRINE and (manual or arrived):
		if point_id==data.scenes.fox_notice.point_id and done(state,"fox_notice") and not done(state,"fox_rescue"): return "fox_choice"
	if manual and map_id==SHRINE:
		for id in ["array_again","wood_door_again","stone_door_again"]:
			if point_id==data.scenes[id].point_id and _stage_allowed(state,id): return id
	return ""

static func doctor_away(state: MapLoadoutState) -> bool:
	return done(state,"invite_doctor") and not done(state,"clinic_arrival") and story(state).active!="clinic_arrival"

static func migrate_root_discovery(saved: Dictionary, receipts: Dictionary) -> void:
	# Keep already issued legacy roots/parcels; unclaimed automatic rewards
	# resume as discovery and must use the ordinary harvesting transaction.
	if saved.active!="root" or receipts.has(data.scenes.root.reward.id) or saved.parcels.has("root"): return
	saved.active = "root_discovery"
	saved.line = 0
	saved.reward_pending = false
	saved.done.erase("root_discovery")

static func gathered(state: MapLoadoutState, event: Dictionary) -> void:
	if event.id!="base.map_event.wumingjiuci.gathering_n31" or not done(state,"root_discovery") or done(state,"root"): return
	var saved := story(state)
	saved.done.append("root")
	saved.updated_at = WorldCalendar.current_day(state.calendar)

static func bag_count(state: MapLoadoutState, item_id: String) -> int:
	var count := 0
	for entry: Dictionary in state.storage.entries():
		if entry.item_id==item_id: count += entry.units.size()
	return count

static func needs_jade_recovery(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return saved.active=="return_jade" and saved.reward_pending and bag_count(state,data.scenes.return_jade.handover.item_id)==0

static func has_medicine(state: MapLoadoutState) -> bool:
	return item_count(state,"base.material.zhixuecao")>0 and item_count(state,"base.material.qingtenggen")>0

static func _consume(state: MapLoadoutState, items: Array, allow_parcels := false) -> String:
	var snapshot := state.snapshot()
	if not snapshot.has("granted_rewards"): snapshot.granted_rewards = {}
	for item: Dictionary in items:
		var remaining := int(item.quantity)
		for entry: Dictionary in state.storage.entries():
			if entry.item_id!=item.item_id: continue
			for unit: Dictionary in entry.units:
				if remaining==0: break
				if snapshot.owned_units.has(unit.id):
					snapshot.owned_units.erase(unit.id)
					remaining -= 1
		if allow_parcels:
			for id: String in snapshot.quests[ID].parcels.keys():
				var parcel: Dictionary = snapshot.quests[ID].parcels[id]
				if remaining==int(parcel.quantity) and parcel.item_id==item.item_id:
					snapshot.granted_rewards[parcel.id] = {"item_id":parcel.item_id,"quantity":parcel.quantity}
					snapshot.quests[ID].parcels.erase(id)
					remaining = 0
		if remaining>0: return "行囊中物品不足，请备齐后再来。"
	return state.restore(snapshot)

static func exit_blocked(state: MapLoadoutState, map_id: String) -> bool:
	return map_id==SHRINE and enabled(state) and done(state,"injured") and not done(state,"beasts_gone")

static func detour_active(state: MapLoadoutState, map_id: String) -> bool:
	if map_id != RIVER: return false
	var saved := story(state)
	return (saved.active == "detour" or "detour" in saved.done) and "entrance" not in saved.done

static func washed_path_available(state: MapLoadoutState) -> bool:
	return story(state).active.is_empty() and _stage_allowed(state,"washed_path")

static func washed_path_trip() -> Dictionary:
	# The detour has a single route to the shrine. N02 always stops travel for the exit.
	var scene: Dictionary = data.scenes.washed_path
	return {"route_id":scene.route_id,"from":scene.point_id,"to":scene.to_point,
		"progress":scene.progress,"destination":scene.to_point,"pending_destination":""}

static func _west_cliff_open(state: MapLoadoutState) -> bool:
	# The traversal skill is undecided. Empty or unknown IDs keep the path sealed.
	var skill_id: String = data.west_cliff.required_skill_id
	if skill_id.is_empty() or state.registry == null or state.registry.library == null: return false
	return state.knowledge.knows_spell(state.registry.library.spells.get(skill_id,{}))

static func courtyard_closed(state: MapLoadoutState) -> bool:
	return enabled(state) and done(state,"injured") and not done(state,"root")

static func point_allowed(state: MapLoadoutState, point_id: String) -> bool:
	if point_id == data.scenes.mirror.point_id:
		return not courtyard_closed(state)
	if not point_id.begins_with(RIVER + ".point."): return true
	if point_id == data.hidden_north_branch.point_id: return false
	if point_id == data.west_cliff.point_id and not _west_cliff_open(state): return false
	return not detour_active(state, RIVER) or point_id in data.detour_access.points

static func gates(state: MapLoadoutState, map_id: String, graph: Dictionary = {}, current_point := "") -> Dictionary:
	var result := {"routes":{},"points":{}}
	if detour_active(state, map_id):
		result = MapTravelState.access_gates(data.detour_access, graph, current_point)
	elif map_id==RIVER and not done(state,"injured"):
		for id: String in data.river_gate_routes: result.routes[id] = true
	if map_id==RIVER:
		# Reapply even on legacy detour paths. Travel permits only an outward edge.
		result.points[data.hidden_north_branch.point_id] = true
		result.routes[data.hidden_north_branch.route_id] = true
		if not _west_cliff_open(state):
			result.points[data.west_cliff.point_id] = true
			result.routes[data.west_cliff.route_id] = true
	if map_id == SHRINE and courtyard_closed(state):
		# The altar is a dead end behind the courtyard. An old save on the
		# altar needs one outward step to N04, then the gate closes behind it.
		result.points[data.scenes.mirror.point_id] = true
		if current_point != data.scenes.mirror.point_id:
			result.points[data.shrine_hidden_point] = true
		for id: String in data.shrine_hidden_routes: result.routes[id] = true
	return result

static func _begin(next: MapLoadoutState, id: String) -> void:
	var saved := story(next)
	saved.active = id
	saved.line = 0
	saved.location = next.map_location.duplicate(true)
	saved.reward_pending = false
	if id=="traces" and saved.accepted_location.is_empty():
		saved.accepted_at = WorldCalendar.current_day(next.calendar)
		saved.accepted_location = RIVER
		next.quest_tracking.ids = [ID]

static func _finish(next: MapLoadoutState) -> void:
	var saved := story(next)
	var id: String = saved.active
	if id not in saved.done: saved.done.append(id)
	saved.active = ""
	saved.line = 0
	saved.location = {}
	saved.reward_pending = false
	if id=="mirror":
		next.narrative.flags["base.story.hewanfengxian.broken_mirror"] = true
		var prompt := _fox_prompt(next)
		if not prompt.is_empty(): _begin(next,prompt)
	if id=="fox_rescue":
		next.narrative.flags["base.story.wumingjiuci.fox_rescued"] = true
		next.narrative.flags[FOX_BANDAGED_FLAG] = true
	if id=="fox_release": next.narrative.flags["base.story.wumingjiuci.fox_released"] = true
	if id=="closing":
		next.narrative.flags["base.story.qingshihewan.cultivator_rescued"] = true
		next.quest_tracking.ids.erase(ID)
	if data.scenes[id].has("next_scene"): _begin(next,data.scenes[id].next_scene)

# Shen hands over the travel funds early. Only the closing line ends the quest.
static func awaiting_experience(state: MapLoadoutState) -> bool:
	var saved := story(state)
	return saved.reward_pending and saved.active=="closing" and saved.line==data.scenes.closing.lines.size()-1 \
		and (state.has_reward(data.scenes.closing.reward.id) or saved.parcels.has("closing"))

static func _continue_after_reward(next: MapLoadoutState) -> void:
	var saved := story(next)
	if saved.line+1<data.scenes[saved.active].lines.size():
		saved.reward_pending = false
		saved.line += 1
	elif saved.active=="closing":
		# An older save can still be awaiting the funds at the very last line.
		saved.reward_pending = true
	else:
		_finish(next)

static func command(state: MapLoadoutState, path: String, action: String, value := "", trip: Dictionary = {}) -> String:
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	next.storage_capacity_rules = state.storage_capacity_rules
	var saved := story(next)
	match action:
		"acknowledge_training_notice":
			if not training_notice_pending(next): return ""
			next.narrative.flags[CULTIVATION_UNLOCKED_FLAG] = true
		"begin_route":
			var crossing := washed_path_trip()
			if value!="washed_path" or not washed_path_available(next) or next.map_location.get("point_id")!=crossing.from:
				return "当前阶段不能触发断路独白。"
			for key in ["route_id","from","to","progress","destination"]:
				if trip.get(key)!=crossing[key]: return "尚未走到旧祠前的断路。"
			_begin(next,value)
		"begin":
			if not data.scenes.has(value): return "河湾对白未配置。"
			if not saved.active.is_empty(): return "" if saved.active==value else "请先完成当前对白。"
			if next.map_location.is_empty(): return "缺少当前剧情地点。"
			var expected := arrival(next,next.map_location.map_id,next.map_location.point_id,true)
			if value=="blocked_exit":
				if not MapEventRegistry.story_allowed(next,next.map_location.point_id) or not exit_blocked(next,next.map_location.map_id) or not done(next,"entrance") or next.map_location.point_id!=data.scenes.blocked_exit.point_id: return "此处不能触发门外观察。"
			elif value!=expected: return "当前地点或阶段不能触发这段对白。"
			if data.scenes[value].has("consume"):
				var consume_error := _consume(next,data.scenes[value].consume,true)
				if not consume_error.is_empty(): return consume_error
			_begin(next,value)
		"advance":
			if saved.active.is_empty() or saved.reward_pending: return ""
			var entry: Dictionary = data.scenes[saved.active]
			var reward_due: bool = entry.has("reward") and not next.has_reward(entry.reward.id) and not saved.parcels.has(saved.active)
			var page := picture_page(saved)
			if page>=0:
				var art: Dictionary = entry.illustration
				saved.line = int(art.pages[page+1].line) if page+1<art.pages.size() else int(art.resume_line)
			elif reward_due and saved.line>=int(entry.get("reward_after_line",entry.lines.size()-1)):
				saved.reward_pending = true
			elif saved.line+1<entry.lines.size(): saved.line += 1
			elif entry.has("choices"): return "请先选择要做的事。"
			elif entry.has("handover") or saved.active=="closing": saved.reward_pending = true
			else: _finish(next)
		"choose":
			if saved.active!="fox_choice" or done(next,"fox_rescue"): return "当前没有可用选项。"
			var target := ""
			for choice: Dictionary in data.scenes.fox_choice.choices:
				if choice.id==value: target = choice.next_scene
			if target.is_empty(): return "未知选项。"
			if target=="fox_leave" and done(next,"fox_leave"): target = "fox_leave_again"
			_begin(next,target)
		"return_for_jade":
			if not needs_jade_recovery(next): return "当前无需返回取玉。"
			# Release a stranded handover without completing it or starting its reply.
			saved.active = ""
			saved.location = {}
			saved.line = 0
			saved.reward_pending = false
		"accept":
			if not saved.reward_pending: return ""
			if awaiting_experience(next):
				CultivationGrowth.award_experience(next.growth,QuestState.completion_experience(data.rewards))
				_finish(next)
			elif data.scenes[saved.active].has("handover"):
				var consume_error := _consume(next,[data.scenes[saved.active].handover])
				if not consume_error.is_empty(): return consume_error
				_finish(next)
			else:
				var reward: Dictionary = data.scenes[saved.active].reward
				var error := next.add_reward(reward)
				if not error.is_empty(): return error
				_continue_after_reward(next)
		"claim_parcels":
			# add_reward restores the candidate. Re-read its quest before removing each parcel.
			if saved.parcels.is_empty(): return ""
			for id: String in saved.parcels.keys():
				var error := next.add_reward(saved.parcels[id])
				if not error.is_empty(): return error
				story(next).parcels.erase(id)
		_: return "未知河湾剧情指令。"
	story(next).updated_at = WorldCalendar.current_day(next.calendar)
	next.quest_tracking = QuestTracking.normalized(next.quest_tracking,QuestTracking.entries(next))
	preload("res://scripts/quests/growth_chronicles.gd").record_new(state.quests, state.narrative, next.quests, next.narrative, next.calendar)
	var error := MapLoadoutStore.save(next,path)
	if not error.is_empty(): return error
	error = state.restore(next.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,path,"river_story")
	return error

static func item_count(state: MapLoadoutState, id: String) -> int:
	var count := 0
	for item: String in state.carried_owned().values():
		if item==id: count += 1
	for reward: Dictionary in story(state).parcels.values():
		if reward.item_id==id: count += int(reward.quantity)
	return count

static func display_entry(state: MapLoadoutState, presentation: Dictionary) -> Dictionary:
	var result := presentation.duplicate(true)
	result.merge(story(state),true)
	result.stage_id = "returning" if done(state,"beasts_gone") else ("shrine" if done(state,"entrance") else ("medicine" if done(state,"injured") else "traces"))
	if done(state,"detour") and not done(state,"entrance"): result.stage_id = "detour"
	for pair in [["medicine","doctor"],["invite_doctor","pickup"],["pickup","clinic"],["clinic_arrival","settling"],["closing","completed"]]:
		if done(state,pair[0]): result.stage_id = pair[1]
	if done(state,"medicine") and not done(state,"return_jade") and not done(state,"invite_doctor"):
		result.stage_id = "return_jade"
	# Starting medicine commits the herb deduction, but not the cure or the jade handover.
	var treating: bool = result.active=="medicine"
	if treating:
		result.introductions.returning = result.introductions.treating
	elif result.stage_id=="returning":
		var missing_blood := item_count(state,"base.material.zhixuecao")==0
		var missing_root := item_count(state,"base.material.qingtenggen")==0
		if missing_blood and missing_root:
			result.introductions.returning = "祠中的事暂告一段落，包里的残镜却让人心里发沉。方才一闪而过的画面究竟是什么，眼下无从分辨。还需备齐止血草与青藤根，再回小庙帮助沈砚舟。"
		elif missing_blood:
			result.introductions.returning = "祠中的事暂告一段落，包里的残镜却让人心里发沉。方才一闪而过的画面究竟是什么，眼下无从分辨。还需备齐止血草，再回小庙帮助沈砚舟。"
		elif missing_root:
			result.introductions.returning = "祠中的事暂告一段落，包里的残镜却让人心里发沉。方才一闪而过的画面究竟是什么，眼下无从分辨。还需备齐青藤根，再回小庙帮助沈砚舟。"
	result.objectives = []
	_objective(result,"injured","沿血迹查看情况",done(state,"injured"),RIVER,20)
	if done(state,"injured"):
		var delivered := treating or done(state,"medicine")
		_objective(result,"zhixuecao","备齐止血草",delivered or item_count(state,"base.material.zhixuecao")>0,RIVER,4,not delivered)
		if not delivered:
			result.objectives.back().merge({"current":bag_count(state,"base.material.zhixuecao"),"inline_count":true},true)
		var root_done := delivered or (done(state,"root") and (not done(state,"beasts_gone") or item_count(state,"base.material.qingtenggen")>0))
		_objective(result,"root","寻找青藤根",root_done,SHRINE if done(state,"entrance") else RIVER,31 if done(state,"entrance") else 3,not delivered)
		if not delivered:
			result.objectives.back().merge({"current":bag_count(state,"base.material.qingtenggen"),"inline_count":true},true)
		if done(state,"detour") and not done(state,"entrance"):
			result.objectives.back().targets = []
	if done(state,"detour"):
		_objective(result,"shelter","前往无名旧祠",done(state,"entrance"),RIVER,2)
	if done(state,"entrance"):
		var prompt := _fox_prompt(state)
		if not prompt.is_empty():
			_objective(result,"leave","救出受伤的小狐狸" if prompt=="fox_reminder" else "去破屋看看",false,SHRINE,17)
		else:
			_objective(result,"leave","取药后返回前院，查看门外动静",done(state,"beasts_gone"),SHRINE,5 if done(state,"courtyard_check") and not done(state,"mirror") else 1)
		result.objectives.back().targets[0].point_marker = done(state,"root")
		# The destination is still the mirror when the spider is on cooldown.
		result.objectives.back().targets[0].story_target = true
	if treating:
		_objective(result,"return","照看沈砚舟的伤势",false,RIVER,20)
		result.objectives.back().targets = []
	elif done(state,"beasts_gone"):
		_objective(result,"return","带着药材返回沈砚舟身边",done(state,"medicine"),RIVER,20)
	if done(state,"medicine"):
		if not done(state,"invite_doctor") or done(state,"return_jade"):
			_objective(result,"jade","归还温玉佩",done(state,"return_jade"),RIVER,20)
		if done(state,"return_jade") or done(state,"invite_doctor"):
			_objective(result,"doctor","回医馆请苏清禾",done(state,"invite_doctor"),TOWN,32)
	if done(state,"invite_doctor"):
		_objective(result,"pickup","带清禾到小庙旁接沈砚舟",done(state,"pickup"),RIVER,20)
	if done(state,"pickup"):
		_objective(result,"settle","送沈砚舟到医馆安置",done(state,"clinic_arrival"),TOWN,32)
	result.rewards = []
	result.has_locked_next = not done(state,"closing")
	if done(state,"clinic_arrival"):
		_clinic_detail(state,result)
	result.rewards.append_array(data.rewards.duplicate(true))
	result.people = []
	var saved := story(state)
	if done(state,"injured") or saved.active=="injured":
		var speaker := "base.npc.shenyanzhou.unknown"
		if done(state,"injured") or saved.line>=3: speaker = "base.npc.shenyanzhou"
		elif saved.line==2: speaker = "base.npc.qinglan.outer_disciple"
		var person: Dictionary = data.speakers[speaker]
		result.people.append({"name":person.name,"portrait":person.portrait})
	if done(state,"medicine"): result.people.append({"name":"苏清禾","portrait":"res://assets/ui-portrait-npc-suqinghe.webp"})
	result.location = QuestTracking.location_card(SHRINE if result.stage_id=="shrine" else RIVER)
	if result.stage_id in ["doctor","clinic","settling","completed"]:
		result.location = QuestTracking.location_card(TOWN)
	return result

static func _clinic_detail(state: MapLoadoutState, result: Dictionary) -> void:
	var saved := story(state)
	var finished := done(state,"closing")
	_objective(result,"listen","听沈砚舟把话说完",finished,TOWN,32)
	for scene: String in ["gift_book","gift_board","closing"]:
		var reward: Dictionary = data.scenes[scene].reward
		var received := state.has_reward(reward.id)
		var packed: bool = saved.parcels.has(scene)
		var mentioned: bool = saved.active==scene and saved.line>=1
		if not received and not packed and (finished or not mentioned and not done(state,scene)): continue
		var status := "已收" if received else ("暂存" if packed else "待领")
		if scene=="closing":
			result.rewards.append({"kind":"spirit_stones","name":"%d 枚灵石"%int(reward.quantity),"quantity":reward.quantity,"badge_text":status})
		else:
			var book := scene=="gift_book"
			var title := "引气诀" if book else "晓岚"
			_objective(result,"book" if book else "board","收下《引气诀》" if book else "收下入门阵盘“晓岚”",received,TOWN,32)
			result.rewards.append({"kind":"item","item_id":reward.item_id,"name":title,"quantity":1,"badge_text":status})
			if packed: result.introductions.settling = result.introductions.book_parcel if book else result.introductions.board_parcel
	if finished and MapLoadoutState.receipt_matches(state.granted_rewards.get(data.scenes.gift_book.reward.id), data.scenes.gift_book.reward) \
			and MapLoadoutState.receipt_matches(state.granted_rewards.get(data.scenes.gift_board.reward.id), data.scenes.gift_board.reward):
		result.introductions.completed = result.introductions.completed_with_gifts

static func _objective(result: Dictionary, id: String, text: String, completed: bool, map_id: String, number: int, count := false) -> void:
	result.objectives.append({"id":id,"text":text,"completed":completed,"show_count":count,"current":1 if completed else 0,"required":1,
		"targets":[{"map_id":map_id,"point_id":map_id+".point.n%02d"%number,"world_location_id":"base.world_location."+map_id.get_slice(".",2)}]})
