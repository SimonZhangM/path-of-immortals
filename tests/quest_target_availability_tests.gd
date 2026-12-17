extends "res://tests/river_bounty_tests.gd"
## Isolated real maps; no mouse input or player saves.

func entry_for(point_id: String) -> Dictionary:
	return {"objectives":[{"completed":false,"targets":[{"map_id":map.definition.id,"point_id":point_id}]}]}

func marked(point_id: String) -> bool:
	for anchor in map.quest_tracker_controller.markers.get_children():
		if anchor.get_meta("point_id")==point_id: return true
	return false

func available(point_id: String) -> bool:
	return not map.quest_tracker_controller._available_markers(entry_for(point_id)).is_empty()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="res://artifacts/quest-target-availability-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	await switch_to("qingshihewan",15)
	var fixture:=town_fixture()
	fixture.quests[MerchantRoadQuest.ID]={"accepted_at":1,"updated_at":1,"accepted_location":RiverQuest.TOWN,"stage":"completed","active":"","line":0,"location":{},"reward_pending":false,"town_talk_done":true}
	fixture.quests[Bounty.ID]=Bounty.initial()
	fixture.quests[Bounty.ID].merge({"accepted_location":Bounty.data.accepted_location,"informed":true},true)
	fixture.quest_tracking.ids=[Bounty.ID]
	for unit: String in fixture.owned_units.keys():
		if fixture.owned_units[unit] in ["base.material.shanlang_fang","base.material.cslz_tusk"]: fixture.owned_units.erase(unit)
	check(state.restore(fixture).is_empty(),"accepted tracked bounty fixture")
	check(map.quest_tracker_controller.markers.get_child_count()==5,"three fang and two tusk targets marked")
	for suffix in ["n12","n30"]:
		var tusk_point := RiverQuest.RIVER+".point."+str(suffix)
		var encounter: String = map.event_registry.by_point[tusk_point]
		check(marked(tusk_point) and available(tusk_point),"live tusk target "+suffix)
		check(map.event_state.resolve_encounter(encounter,"victory") and not marked(tusk_point),"depleted tusk source hidden")
		map.event_state.encounters[encounter].remaining_days=0
		check(map.event_state.respawn_encounter(encounter) and marked(tusk_point),"tusk source reappears")
	var point_id:=RiverQuest.RIVER+".point.n27"
	var event_id: String=map.event_registry.by_point[point_id]
	check(map.event_state.resolve_encounter(event_id,"victory"),"defeat wolf through event state")
	check(not marked(point_id) and map.quest_tracker_controller.markers.get_child_count()==4,"victory immediately hides only depleted target")
	check(map.sign_motion.signs[point_id].finished,"hidden target matches inactive road sign")
	map.event_state.encounters[event_id].remaining_days=0
	check(map.event_state.respawn_encounter(event_id),"respawn wolf")
	check(marked(point_id),"respawn restores tracked marker without reopening tracker")
	check(not map.sign_motion.signs[point_id].finished,"restored target matches active road sign")
	# Persisted calendar cooldowns must work on restore and on expiry, too.
	fixture=state.snapshot()
	fixture.encounter_cooldowns={}
	fixture.encounter_cooldowns[event_id]=WorldCalendar.current_day(state.calendar)+1
	check(state.restore(fixture).is_empty(),"restore cooldown fixture")
	check(not marked(point_id),"loaded cooldown hides marker")
	fixture.encounter_cooldowns[event_id]=WorldCalendar.current_day(state.calendar)
	check(state.restore(fixture).is_empty(),"restore expired cooldown")
	check(marked(point_id),"expired cooldown restores marker")
	# The generic rule applies equally to chest, herb and ore targets.
	await switch_to("xiyuanyaopo",1)
	var tested:= {}
	for event: Dictionary in map.event_registry.events.values():
		if event.type not in ["gathering","chest"]: continue
		if not map.event_state.target_available(event.point_id): continue
		tested[event.type]=true
		if event.id.contains("mining"): tested["mining"]=true
		check(available(event.point_id),"live resource target: "+event.id)
		map.event_state.completed[event.id]=true
		check(not available(event.point_id),"depleted resource hidden: "+event.id)
		map.event_state.completed.erase(event.id)
		check(available(event.point_id),"reactivated resource restored: "+event.id)
		event.enabled=false
		check(not available(event.point_id),"disabled resource hidden: "+event.id)
		event.enabled=true
		event.requires_story_flags=["test.quest_target_unlock"]
		check(not available(event.point_id),"locked resource hidden: "+event.id)
		state.narrative.flags["test.quest_target_unlock"]=true
		check(available(event.point_id),"unlocked resource restored: "+event.id)
		state.narrative.flags.erase("test.quest_target_unlock")
		event.erase("requires_story_flags")
		event.requires_completed=["test.quest_target_prerequisite"]
		check(not available(event.point_id),"unmet prerequisite hides resource: "+event.id)
		map.event_state.completed["test.quest_target_prerequisite"]=true
		check(available(event.point_id),"completed prerequisite restores resource: "+event.id)
		map.event_state.completed.erase("test.quest_target_prerequisite")
		event.erase("requires_completed")
		if event.type=="chest":
			var old_claimed: Callable=map.event_state.reward_claimed
			map.event_state.reward_claimed=func(_id: String): return true
			check(not available(event.point_id),"claimed chest hidden before completion sync")
			map.event_state.reward_claimed=old_claimed
	check(tested.has("chest") and tested.has("gathering") and tested.has("mining"),"actual map covers chest, herbs and mining")
	var before:=state.snapshot()
	var session_before: Dictionary=map.event_state.completed.duplicate(true)
	for event: Dictionary in map.event_registry.events.values(): available(event.point_id)
	check(state.snapshot()==before and session_before==map.event_state.completed and not map.event_state.is_active(),"availability queries never mutate state or start interactions")
	var exit_entry: Dictionary={"objectives":[{"completed":false,"targets":[Bounty.board()]}]}
	check(map.quest_tracker_controller._available_markers(exit_entry).size()==1,"cross-map exit guidance preserved")
	var ordinary: String=map.definition.id+".point.n01"
	check(available(ordinary),"authored non-resource waypoint remains eligible")
	map.deactivate_location()
	map.free()
	state=null
	await settle()
	print("Quest target availability: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
