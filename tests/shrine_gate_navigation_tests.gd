extends "res://tests/shrine_flow_tests.gd"

const COURTYARD := SHRINE+".point.n04"
const ALTAR := SHRINE+".point.n05"
const SPIDER := "base.map_event.wumingjiuci.encounter_n04"
const HERB := "base.material.zhixuecao"
const ROOT_HERB := "base.material.qingtenggen"

func entry() -> Dictionary:
	for task: Dictionary in QuestTracking.entries(state):
		if task.id==RiverQuest.ID: return task
	return {}
func goal(id: String) -> Dictionary:
	for row: Dictionary in entry().objectives:
		if row.id==id: return row
	return {}
func marker(number: int) -> void:
	var target := "base_map_quyu_wumingjiuci_point_n%02d" % number
	check(map.quest_tracker_controller.markers.has_node(target), "location targets N%02d" % number)
	var other := "base_map_quyu_wumingjiuci_point_n%02d" % (5 if number==1 else 1)
	check(not map.quest_tracker_controller.markers.has_node(other), "no competing courtyard location")
func counts() -> void:
	for pair in [["zhixuecao",HERB],["root",ROOT_HERB]]:
		check(goal(pair[0]).current==RiverQuest.bag_count(state,pair[1]), "actual bag quantity for " + pair[0])
		check(goal(pair[0]).required==1 and goal(pair[0]).inline_count, "inline denominator remains one")

func approach_altar() -> void:
	arrive(4)
	check(not map.event_state.is_active() and not map.event_registry.by_point.has(COURTYARD), "no fight on the courtyard junction")
	check(map.travel.request_destination(ALTAR), "walk from N04 to altar")
	map.travel.advance(100)
	check(map.event_state.active_id==SPIDER and map.event_state.phase=="encounter", "same spider moved to N05")
	check(RiverQuest.story(state).active.is_empty() and not RiverQuest.allowed(state,"mirror"), "live spider takes priority")

func rescue_after_mirror() -> void:
	check(not RiverQuest.allowed(state,"beasts_gone") and RiverQuest.exit_blocked(state,SHRINE), "mirror alone does not open the gate")
	check(goal("leave").text=="去破屋看看", "the first sound does not identify the fox")
	finish_scene("fox_call")
	marker(17)
	arrive(1)
	finish_scene("fox_call")
	check(not map.is_exit_open() and not map.event_state.is_active(), "gate reminder releases control without allowing departure")
	for outcome in ["retreat","victory"]:
		place(14)
		check(map.travel.request_destination(SHRINE+".point.n16"), "revealed approach leads to N16")
		map.travel.advance(100)
		check(map.event_state.active_id=="base.map_event.wumingjiuci.encounter_n16", "the existing spider guards the route")
		if map.event_state.phase!="encounter": return
		await resolve_shrine_battle(outcome,SHRINE+".point.n14",SHRINE+".point.n16")
		check(not RiverQuest.done(state,"fox_notice") and RiverQuest.exit_blocked(state,SHRINE), "the spider alone never counts as a rescue")
	check(map.travel.request_destination(SHRINE+".point.n17"), "exploring N16 reveals the final step to the fox")
	map.travel.advance(100)
	finish_scene("fox_notice")
	map.river_story_controller.choose("leave")
	finish_scene("fox_leave")
	arrive(1)
	finish_scene("fox_reminder")
	check(not map.is_exit_open() and goal("leave").text=="救出受伤的小狐狸", "known fox remains at N17")
	arrive(17)
	check(RiverQuest.story(state).active=="fox_choice" and RiverQuest.event("fox_choice",state).lines[0].contains("抬起了头"), "return skips the introduction")
	map.river_story_controller.choose("leave")
	finish_scene("fox_leave_again")
	check(not map.event_state.is_active() and not RiverQuest.done(state,"fox_rescue"), "repeat postponement returns control")
	arrive(17)
	map.river_story_controller.choose("rescue")
	for i in 9: map._advance_dialogue()
	check(RiverQuest.story(state).active=="fox_rescue" and map.dialogue.text_label.get_parsed_text().contains("红布条"), "bandaging occurs before rescue is recorded")
	check(not state.narrative.flags.get(RiverQuest.FOX_BANDAGED_FLAG,false), "an unfinished rescue grants no history")
	await switch_to("wumingjiuci",17)
	check(RiverQuest.story(state).line==9 and not map.dialogue.picture.requested_visible, "reload resumes the knot without showing the trapped fox")
	finish_scene("fox_rescue")
	check(state.narrative.flags.get(RiverQuest.FOX_BANDAGED_FLAG,false) and RiverQuest.event("fox_release",state).lines[2].contains("红布"), "release remembers the dressing")
	check(not RiverQuest.done(state,"fox_release") and RiverQuest.allowed(state,"beasts_gone"), "release is outside the gate")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/shrine-gate-navigation-20261103/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"index.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	await switch_to("wumingjiuci",31)
	var fixture := state.snapshot()
	for id: String in fixture.quests[QuestState.ID].counts: fixture.quests[QuestState.ID].counts[id] = 1
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	# An early, pre-harvest exit attempt must not satisfy the new return visit.
	fixture.quests[RiverQuest.ID].done = ["traces","injured","detour","entrance","blocked_exit","root"]
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quest_tracking = {"ids":[RiverQuest.ID],"shown":true}
	check(state.restore(fixture).is_empty(), "post-harvest fixture")
	for pair in [[HERB,3],[ROOT_HERB,2]]:
		check(state.add_reward({"id":"base.map_reward.test.gate."+pair[0],"item_id":pair[0],"quantity":pair[1]}).is_empty(), "multiple herb units")
	counts()
	check(goal("zhixuecao").current>=3 and goal("root").current>=2, "quantities do not clamp at one")
	var ready := state.snapshot()
	map.set_task_open(true)
	map.task_screen.task_list.select_task(RiverQuest.ID)
	for dimensions in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = dimensions
		await settle()
		for id in ["zhixuecao","root"]:
			var row: Dictionary = goal(id)
			var control: Node = map.task_screen.detail_body.objective_rows.get_node("Objective_"+id)
			check(control.get_node("ObjectiveText").text==row.text+"（%d/1）"%row.current, "inline actual count rendered for " + id)
			check(not control.has_node("ProgressCount"), "no duplicate right-hand count")
		await shot("herb-counts-%d" % dimensions.x)
	map.set_task_open(false)
	root.size = Vector2i(1920,1080)
	for id in [HERB,ROOT_HERB]:
		check(state.transfer_warehouse("base.warehouse.qingshizhen.home",id,false,false,RiverQuest.bag_count(state,id)).is_empty(), "store herbs in warehouse")
	counts()
	check(goal("zhixuecao").current==0 and goal("root").current==0, "warehouse herbs excluded from bag counts")
	check(state.restore(ready).is_empty(), "restore stocked bag")
	var parcel_case := MapLoadoutStore.candidate(state)
	var parcel_snapshot: Dictionary = parcel_case.state.snapshot()
	parcel_snapshot.quests[RiverQuest.ID].parcels.root = RiverQuest.data.scenes.root.reward.duplicate(true)
	check(parcel_case.state.restore(parcel_snapshot).is_empty(), "unclaimed root parcel fixture")
	var parcel_entry := RiverQuest.display_entry(parcel_case.state,entry())
	for row: Dictionary in parcel_entry.objectives:
		if row.id=="root": check(row.current==RiverQuest.bag_count(state,ROOT_HERB), "unclaimed parcel excluded from bag count")
	check(MapLoadoutStore.save(state,path).is_empty(), "save stocked post-harvest state")
	marker(1)
	check(RiverQuest.exit_blocked(state,SHRINE), "cannot leave before mirror")
	approach_altar()
	map._retreat_encounter()
	check(map.travel.current_node_id==COURTYARD and not RiverQuest.done(state,"mirror"), "bypass returns to N04 without the mirror")
	marker(1)
	arrive(1)
	check(RiverQuest.story(state).active=="courtyard_check" and map.dialogue.visible and not map.is_exit_open(), "gate automatically starts existing observation")
	marker(1)
	map._advance_dialogue()
	check(RiverQuest.story(state).line==1 and not RiverQuest.done(state,"courtyard_check"), "last observation line still keeps gate target")
	marker(1)
	var before := state.snapshot()
	map.inventory_save_path = directory+"missing/fail.json"
	map._advance_dialogue()
	check(state.snapshot()==before, "failed observation save does not switch target")
	map.inventory_save_path = path
	await switch_to("wumingjiuci",1)
	check(RiverQuest.story(state).active=="courtyard_check" and RiverQuest.story(state).line==1, "gate dialogue cursor resumes")
	marker(1)
	finish_scene("courtyard_check")
	check(not map.is_exit_open() and RiverQuest.exit_blocked(state,SHRINE), "observing beasts does not open exit")
	marker(5)
	check(Files.read(path).quests[RiverQuest.ID].done.has("courtyard_check"), "gate check persisted before marker switches")
	await switch_to("wumingjiuci",1)
	marker(5)
	check(RiverQuest.story(state).active.is_empty(), "completed gate observation does not repeat on reload")
	var prior_victory := state.snapshot()
	clear_altar_spider(prior_victory)
	check(state.restore(prior_victory).is_empty() and RiverQuest.arrival(state,SHRINE,ALTAR)=="mirror", "old spider cooldown still permits collecting the mirror")
	marker(5)
	check(state.advance_days(20,"base.test.shrine_wait").is_empty(), "previous cooldown expires normally")
	map._sync_calendar(false)
	map.river_story_controller.refresh()
	approach_altar()
	await resolve_shrine_battle("retreat", COURTYARD, ALTAR)
	check(not RiverQuest.done(state,"mirror") and not map.event_state.is_active(), "retreat does not start mirror dialogue")
	approach_altar()
	await resolve_shrine_battle("victory", COURTYARD, ALTAR)
	marker(5)
	check(map.dialogue.visible and RiverQuest.story(state).active=="mirror", "winning begins mirror dialogue")
	finish_scene("mirror")
	map._accept_reward()
	finish_scene("mirror")
	await rescue_after_mirror()
	marker(1)
	arrive(1)
	finish_scene("beasts_gone")
	check(map.is_exit_open() and not RiverQuest.exit_blocked(state,SHRINE), "mirror and final observation retain normal exit")
	map._cancel_exit()
	var completed := state.snapshot()
	completed.quests[RiverQuest.ID].done.append_array(["medicine","return_jade","return_jade_reply","invite_doctor","pickup","clinic_arrival","gift_book","gift_board","closing"])
	check(state.restore(completed).is_empty(), "completed quest before respawn")
	var mirror_count := RiverQuest.item_count(state,RiverQuest.data.scenes.mirror.reward.item_id)
	check(state.advance_days(20,"base.test.shrine_wait").is_empty(), "wait until the spider returns")
	map._sync_calendar(false)
	approach_altar()
	await resolve_shrine_battle("victory", COURTYARD, ALTAR)
	check(not map.event_state.is_active() and not map.dialogue.visible and RiverQuest.story(state).active.is_empty(), "respawn victory is an ordinary fight")
	check(not map._try_start_event(ALTAR,"click",true) and RiverQuest.item_count(state,RiverQuest.data.scenes.mirror.reward.item_id)==mirror_count, "no repeated dialogue or mirror")
	# Existing mirror saves resume without inventing a forced trip back to the gate.
	for active in [true,false]:
		var legacy := ready.duplicate(true)
		if active:
			legacy.quests[RiverQuest.ID].active = "mirror"
			legacy.quests[RiverQuest.ID].line = 4
			legacy.quests[RiverQuest.ID].location = {"map_id":SHRINE,"point_id":SHRINE+".point.n05"}
		else: legacy.quests[RiverQuest.ID].done.append("mirror")
		check(state.restore(legacy).is_empty(), "legacy mirror state accepted")
		var restored_units: Dictionary = state.snapshot().owned_units.duplicate(true)
		if not active: restored_units.erase("reward.%s.0" % RiverQuest.data.scenes.mirror.reward.id)
		check(RiverQuest.done(state,"courtyard_check") and restored_units==legacy.owned_units, "legacy mirror bypass preserves inventory")
		check(RiverQuest.story(state).active==("mirror" if active else ""), "legacy cursor retained")
		if active:
			check(RiverQuest.arrival(state,SHRINE,ALTAR)=="mirror", "a saved mirror cursor takes precedence over the relocated spider")
			state.set_map_location(SHRINE,ALTAR)
			check(MapLoadoutStore.save(state,path).is_empty(), "save old mirror cursor")
			await switch_to("wumingjiuci",5)
			check(map.dialogue.visible and RiverQuest.story(state).line==4, "legacy mirror resumes at its saved line without fighting")
			finish_scene("mirror")
			check(map.reward_dialog.visible and RiverQuest.story(state).reward_pending, "pre-receipt save still gets its first mirror")
			map._accept_reward()
			finish_scene("mirror")
			finish_scene("fox_call")
			check(RiverQuest.done(state,"mirror") and not map.event_state.is_active(), "finishing the old dialogue does not force a fight")
	var old_gate := ready.duplicate(true)
	old_gate.quests[RiverQuest.ID].active = "blocked_exit"
	old_gate.quests[RiverQuest.ID].line = 1
	old_gate.quests[RiverQuest.ID].location = {"map_id":SHRINE,"point_id":SHRINE+".point.n01"}
	check(state.restore(old_gate).is_empty(), "legacy post-harvest gate warning accepted")
	check(RiverQuest.story(state).active=="courtyard_check" and RiverQuest.story(state).line==1, "same gate dialogue cursor adopts new navigation boundary")
	old_gate.quests[RiverQuest.ID].done.erase("root")
	check(state.restore(old_gate).is_empty() and RiverQuest.story(state).active=="blocked_exit", "pre-harvest gate warning remains ordinary warning")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	map = null
	await settle()
	print("SHRINE GATE NAVIGATION: %d checks; %d failures. %s" % [checks,failures,directory])
	quit(1 if failures else 0)
