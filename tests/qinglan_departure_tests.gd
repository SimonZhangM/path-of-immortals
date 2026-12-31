extends "res://tests/river_quest_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")

func finish_departure() -> void:
	var count := 0
	while not Departure.story(state).active.is_empty() and count<60:
		if Departure.story(state).reward_pending: map._accept_reward()
		else: map._advance_dialogue()
		count += 1
	check(count<60,"chapter scene ends")

func task_entry(id := Departure.ID) -> Dictionary:
	for row: Dictionary in QuestTracking.entries(state):
		if row.id==id: return row
	return {}

func finish_garden_fixture(snapshot: Dictionary) -> void:
	const Q = preload("res://scripts/quests/mountain_side_quests.gd")
	var quests: Dictionary = snapshot.quests
	quests[Q.FOX].done = Q.FoxReturn.STEPS.duplicate()
	quests[Q.FOX].accepted_location = Q.data.quests[Q.FOX].accepted_location
	Q.Ali.Roster.recruit(snapshot.narrative,Q.Ali.Roster.FOX)
	quests[Q.SPRING].done = Q.Ali.STEPS.duplicate()
	quests[Q.SPRING].accepted_location = Q.data.quests[Q.SPRING].accepted_location
	quests[Q.SPRING].transfers = ["spring"]
	quests[Q.SPRING].outcome = "victory"
	snapshot.narrative.flags[Q.Ali.Roster.HUMAN] = true
	quests[Q.BRIDGE].accepted_location = Q.data.quests[Q.BRIDGE].accepted_location
	quests[Q.BRIDGE].done = Q.GARDEN_STEPS.duplicate()
	snapshot.narrative.flags[Q.BRIDGE_FINISHED] = true
	quests[Departure.ID].accepted_location = Departure.data.accepted_location
	quests[Departure.ID].done.append_array(["return_plan","shrine_exit"])
	snapshot.narrative.flags[Departure.ACCEPTED_FLAG] = true
	snapshot.narrative.flags[Departure.READY_FLAG] = true
	snapshot.narrative.flags[Q.Ali.Roster.TRAVEL_AS_FOX] = true

func check_first_return() -> void:
	const Q = preload("res://scripts/quests/mountain_side_quests.gd")
	await switch_to("qingshizhen",30)
	check(Departure.story(state).active=="town_return" and map.travel.paused and not Departure.accepted(state) and task_entry().is_empty(),"first town return does not start Qinglan")
	if failures: return
	finish_departure()
	check(Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.town_return.point_id)=="","no repeat on reload")
	check(Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.pharmacy.point_id).is_empty(),"no premature farewell")
	var fixture := state.snapshot()
	var fox: Dictionary = fixture.quests[Q.FOX]
	fox.done = ["invite","ask","search","settle"]
	fox.accepted_location = Q.data.quests[Q.FOX].accepted_location
	fixture.map_location = Departure.data.locations.fox_basket.duplicate()
	check(state.restore(fixture).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"settled with the owner")
	await switch_to("qingshizhen",3)
	check(Q.story(state,Q.FOX).active=="home","recognition at home")
	if failures: return
	for i in Q.data.quests[Q.FOX].scenes.home.lines.size(): map._advance_dialogue()
	check(map.reward_dialog.visible,"experience before basket")
	map._accept_reward()
	check(Departure.story(state).active=="fox_basket" and map.travel.paused and not map.qinglan_departure_controller.owns_dialogue(),"notice before the next line")
	await create_timer(2.1).timeout
	check(map.qinglan_departure_controller.owns_dialogue() and map.travel.paused,"no movement gap after joining")
	if failures: return
	finish_departure()
	check(QuestTracking.targets(task_entry(Departure.TRIP_ID))[0].point_id.ends_with(".xiyuanyaopo.point.n01"),"only guide to the slope")
	await switch_to("xiyuanyaopo",1)
	check(task_entry(Departure.TRIP_ID).is_empty() and state.quest_tracking.ids.is_empty(),"no chapter guidance on the slope")
	await switch_to("qingshizhen",4)
	check(task_entry(Departure.TRIP_ID).is_empty(),"re-entering town does not reinstate the slope marker")
	var with_letter := state.snapshot()
	with_letter.map_location = OldLampQuest.data.places.falls.duplicate()
	with_letter.erase("map_previous_location")
	with_letter.quests[OldLampQuest.ID].stage = "blocked"
	with_letter.quests[OldLampQuest.ID].was_blocked = true
	with_letter.quests[OldLampQuest.ID].accepted_location = OldLampQuest.data.accepted_location
	check(state.restore(with_letter).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"previous mortal visit to the stone")
	await switch_to("xiyuanyaopo",19)
	check(Departure.story(state).active=="fox_falls_known","the fox reaches the falls before the original revisit")
	if failures: return
	finish_departure()
	check(OldLampQuest.story(state).active=="revisit" and not OldLampQuest.stone_open(state) and not map.is_exit_open(),"resume the letter without bypassing the stone")
	check(task_entry(Departure.TRIP_ID).is_empty() and Departure.TRIP_ID not in state.quest_tracking.ids,"the locked cave cannot direct the player to the east exit")
	var unread := with_letter.duplicate(true)
	unread.quests[OldLampQuest.ID] = OldLampQuest.initial()
	check(state.restore(unread).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"unread letter")
	await switch_to("xiyuanyaopo",19)
	check(Departure.story(state).active=="fox_falls" and not OldLampQuest.stone_open(state),"fox at N19 replaces discovery")
	if failures: return
	finish_departure()
	check(OldLampQuest.stone_open(state) and not OldLampQuest.accepted(state) and map.is_exit_open(),"passage without taking the letter")
	await switch_to("pangenyouku",8)
	arrive(9)
	check(OldLampQuest.story(state).active=="east_first","the fox leads through the east passage")
	for i in 12:
		if OldLampQuest.story(state).active.is_empty(): break
		map._advance_dialogue()
	check(OldLampQuest.story(state).stage=="unseen" and state.narrative.flags.get(OldLampQuest.EAST_FOUND,false) and map.is_exit_open(),"no fabricated lamp quest or penalty")
	var letter := state.snapshot()
	await switch_to("tingchaoyuan",5)
	check(Departure.story(state).active=="fox_coast" and map.travel.paused and Departure.marker_points(state,map.definition.id).is_empty(),"coast hint without marker")
	if failures: return
	map._advance_dialogue()
	await switch_to("tingchaoyuan",5)
	check(Departure.story(state).active=="fox_coast" and Departure.story(state).line==1,"resume the coast hint")
	for i in 6: map._advance_dialogue()
	check(map.dialogue.picture.requested_visible and map.dialogue.picture.illustration.texture.resource_path.ends_with("ali-coast.png"),"fox approaches the player's shoulder")
	finish_departure()
	check(state.narrative.flags.get("base.story.ali.coast_hug",false),"only a finished hug is remembered")
	check(Departure.arrival(state,map.definition.id,map.travel.current_node_id)=="" and state.quest_tracking.ids.is_empty(),"coast once without guidance")
	await switch_to("qinglanshandao",38)
	check(Departure.story(state).active=="fox_vine" and map.travel.paused,"before meeting the ape")
	check(Departure.data.town_pass.mountain_route in map.travel.blocked_routes and map.definition.id+".route.r41" not in map.travel.blocked_routes and map.definition.id+".route.r19" in map.travel.blocked_routes,"ape accessible, still guards the cave, sect shortcut closed: "+str(map.travel.blocked_routes))
	finish_departure()
	check(state.quest_tracking.ids.is_empty() and task_entry(Q.SPRING).is_empty(),"no quest before transformation")
	var road: String = map.definition.id
	var guard := road+".point.n18"
	var cave := road+".point.n19"
	check(map.travel.request_destination(guard),"coastal trail leads to the ape")
	map.travel.advance(30.0)
	check(map.travel.current_node_id==guard and map.event_state.active_id=="base.map_event.ali.stone" and (map.encounter_dialog==null or not map.encounter_dialog.visible),"stone before first encounter")
	if failures: return
	for i in 3: map._advance_dialogue()
	await switch_to("qinglanshandao",18)
	check(map.event_state.line_index==3 and map.dialogue.picture.requested_visible and map.dialogue.picture.illustration.texture.resource_path.ends_with("ali-stone.png"),"shield illustration on resume")
	for i in 4: map._advance_dialogue()
	check(map.event_state.phase=="encounter" and map.travel.paused,"hand off without an idle frame")
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	check(map.encounter_dialog.visible and not map.encounter_dialog.offer_button.visible and not map.dialogue.visible,"ordinary choice without fruit")
	map._retreat_encounter()
	check(map.travel.request_destination(guard),"return after retreat")
	map.travel.advance(30.0)
	check(map.encounter_dialog.visible and not map.dialogue.visible,"no second stone")
	map._retreat_encounter()
	check(map.travel.current_node_id==road+".point.n38","retreat back to coast")
	var ape: Dictionary = map.event_registry.events[map.event_registry.by_point[guard]]
	state.narrative.flags[ape.offering.peace_flag] = true
	map.river_story_controller.refresh()
	check(map.travel.request_destination(guard),"revisit when the ape is gone")
	map.travel.advance(30.0)
	check(not map.travel.request_destination(road+".point.n17") and map.travel.request_destination(cave),"no shortcut even after the ape leaves")
	map.travel.advance(30.0)
	check(map.is_exit_open() and map._active_exit.target_point.ends_with(".biluolingyuan.point.n05"),"cave accessible before inspection")
	map._cancel_exit()
	letter.quests[OldLampQuest.ID].stage = "yard"
	letter.map_location = OldLampQuest.data.places.yard.duplicate()
	check(state.restore(letter).is_empty() and OldLampQuest.command(state,path,"begin","yard").is_empty(),"later letter")
	for i in 35:
		if OldLampQuest.story(state).active.is_empty(): break
		if not OldLampQuest.command(state,path,"advance").is_empty(): break
	check(OldLampQuest.story(state).stage=="open" and OldLampQuest.cave_locked(state),"no second rock, the search still matters")

func run() -> void:
	create_timer(145).timeout.connect(func(): quit(2))
	directory = "user://qinglan-departure-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,"base.map.quyu.baishacun",5)
	await switch_to("baishacun",5)
	if not map.startup_error.is_empty(): quit(1); return
	check(Departure.configuration_error().is_empty(),"content valid")
	var fixture := state.snapshot()
	fixture.narrative.identity.gender = "male"
	fixture.growth.realm = 5
	fixture.growth.layer = 1
	check(state.restore(fixture).is_empty() and not Departure.available(state) and task_entry().is_empty(),"high test realm alone cannot unlock chapter")
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	fixture.quests[MerchantRoadQuest.ID].accepted_location = "base.map.quyu.qingshizhen"
	fixture.quests[HomecomingQuest.ID].accepted_location = HomecomingQuest.data.shop.map_id
	fixture.quests[HomecomingQuest.ID].letter_received = true
	fixture.quests[HomecomingQuest.ID].home_reunited = true
	fixture.quests[HomecomingQuest.ID].guidance_completed = true
	fixture.narrative.flags[HomecomingQuest.FIRST_QI_FLAG] = true
	fixture.narrative.flags[HomecomingQuest.PREPARATION_FLAG] = true
	fixture.quests.erase(Departure.ID)
	check(state.restore(fixture).is_empty() and Departure.story(state)==Departure.initial(),"legacy save gains inactive chapter without invented progress")
	check(map.homecoming_story_controller.try_arrival(HomecomingQuest.data.home.point_id),"main three ending starts")
	for step in HomecomingQuest.data.scenes.rejoice.lines.size():
		if HomecomingQuest.story(state).reward_pending: break
		map._advance_dialogue()
	check(HomecomingQuest.story(state).reward_pending and not Departure.accepted(state),"claim homecoming experience before the meal")
	map._accept_reward()
	await create_timer(0.3).timeout
	check(HomecomingQuest.completed(state) and map.travel.paused and map.qinglan_departure_controller.owns_dialogue(),"meal hands off without leaving dialogue")
	check(Departure.story(state).active=="mother" and not Departure.accepted(state) and task_entry().is_empty(),"mother starts without opening Qinglan")
	if failures: quit(1); return
	await shot("01-mother")
	map._advance_dialogue()
	await switch_to("baishacun",5)
	check(Departure.story(state).active=="mother" and Departure.story(state).line==1,"started chapter resumes exact line")
	finish_departure()
	check(not map.travel.paused and Departure.story(state).done==["mother"],"first stage ends freely")
	check(not Departure.accepted(state) and task_entry().is_empty() and not state.narrative.flags.get(Departure.ACCEPTED_FLAG,false),"no Qinglan quest or acceptance fact after meal")
	check(task_entry(Departure.TRIP_ID).objectives.size()==1 and task_entry(Departure.TRIP_ID).objectives[0].id=="board","only the board before the garden")
	await check_first_return()
	if failures: quit(1); return
	var after_mother := state.snapshot()
	finish_garden_fixture(after_mother)
	check(state.restore(after_mother).is_empty(),"completed garden unlocks farewells")
	check(task_entry().objectives.size()==2 and QuestTracking.targets(task_entry()).size()==2,"both friends before Xie")
	check(MapLoadoutStore.save(state,path).is_empty(),"save town departure")
	await switch_to("qingshizhen",2)
	check(Departure.arrival(state,Departure.data.locations.outpost.map_id,Departure.data.locations.outpost.point_id)=="outpost_new","can visit directly after the garden")
	arrive(7)
	check(map.event_state.active_id=="base.map_event.town.guard_denied" and Departure.data.town_pass.north_route in map.travel.blocked_routes,"the guard blocks anyone without a token")
	map._advance_dialogue()
	check(not state.narrative.flags.get(Departure.GUARD_ASKED,false) and map.dialogue.speaker_name.text=="旁白","finish guard answer before learning the rule")
	map._advance_dialogue()
	check(not map.event_state.is_active() and not Departure.town_cleared(state) and state.narrative.flags.get(Departure.GUARD_ASKED,false),"warning alone cannot release gate")
	check(QuestTracking.targets(task_entry()).size()==3,"asking the guard adds the outpost lead after the garden")
	arrive(32)
	check(Departure.story(state).active=="clinic_outing","clinic farewell can precede pharmacy")
	var current := Departure.event("clinic_outing",state)
	check("小狐狸" in current.lines[2] and "两个" in current.lines[3] and "药堂的门" in current.lines[36],"Qinghe invites both travelers and keeps the promise")
	check(current.female_lines.has("15") and current.no_root_lines.has("20"),"clinic alternate lines follow the insertion")
	for scene in ["clinic","clinic_outing"]:
		var entry := Departure.event(scene)
		check("又添了两本" in entry.lines[23] and "药堂的门" in entry.lines[30],"medical books and the promised visit "+scene)
		check(("路上当心" in entry.lines[-1])==(scene=="clinic_outing"),"clinic endings remain distinct")
		var old := Departure.story(state).duplicate(true)
		old.active = scene
		old.erase("return_visit")
		old.dialogue_revision = 5
		for cursor in 29:
			old.line = cursor
			var upgraded := Departure.normalized(old)
			check(Departure.valid(old) and Departure.valid(upgraded) and Departure.normalized(upgraded)==upgraded,"clinic v5 "+scene+"/"+str(cursor))
			if cursor in [17,18,19]: check("医书" in entry.lines[upgraded.line],"establish books before the follow-up question")
		old.line = 29
		check(not Departure.valid(old),"reject out-of-range old clinic lines")
	await shot("03-clinic")
	finish_departure()
	check(not MountainSideQuests.available(state,MountainSideQuests.QINGHE),"outing waits for all three conversations")
	arrive(14)
	check(Departure.story(state).active=="pharmacy","pharmacy farewell follows independently")
	await shot("02-pharmacy")
	var stock := state.storage.quantities_by_item()
	var visit := Departure.event("pharmacy",state)
	check("小狐狸" in visit.lines[2] and Departure.story(state).has("return_visit"),"returning fox accompanies the visit")
	for i in 7: map._advance_dialogue()
	await switch_to("qingshizhen",14)
	check(Departure.story(state).line==7 and Departure.event("pharmacy",state).lines==visit.lines,"same herb dialogue on reload")
	finish_departure()
	check(state.storage.quantities_by_item()==stock and not Departure.story(state).has("return_visit"),"no item transfer or lingering snapshot")
	arrive(1)
	check(Departure.story(state).active=="outpost_new","outpost follows both farewells; strangers exchange names")
	await shot("04-outpost")
	map._advance_dialogue(); map._advance_dialogue()
	check(state.narrative.flags.get(Departure.NAME_FLAG,false),"name fact established after self introduction")
	map._advance_dialogue()
	await settle()
	var shown_text: String = map.dialogue.text_label.get_parsed_text()
	check(not shown_text.contains("{player.cultivation}") and shown_text.contains("化神"),"cultivation line reads the player realm: "+shown_text)
	map._advance_dialogue()
	check(state.narrative.flags.get("base.story.xieyunshu.knows_cultivation",false),"cultivation knowledge follows spoken line")
	await switch_to("qingshizhen",1)
	check(Departure.story(state).active=="outpost_new" and Departure.story(state).line==4,"new acquaintance branch remains stable across reload")
	var yunshu := Departure.event("outpost_new",state)
	check("北门" in yunshu.lines[1] and yunshu.lines[-4]=="嗯，这只小狐狸跟我一道走。","guard referral and fox fit the introduction")
	while Departure.story(state).line<yunshu.lines.size()-1: map._advance_dialogue()
	var before := state.snapshot()
	check(not Departure.command(state,directory+"missing/fail.json","advance").is_empty() and state.snapshot()==before,"failed final save does not grant token or complete stage")
	map._advance_dialogue()
	check(Departure.story(state).token_received and Departure.story(state).done.has("outpost"),"token receipt recorded once at fourth-stage ending")
	check(task_entry().stage_id=="check_token" and Departure.has_town_token(state) and not Departure.town_cleared(state),"receipt and physical pass before inspection")
	check(task_entry().objectives.back().id=="town_guard" and QuestTracking.targets(task_entry())[0].point_id==Departure.data.locations.town_guard.point_id,"first target town guard")
	check(not state.narrative.flags.get("base.story.qinglan.joined",false),"conversation does not grant admission")
	check(Departure.arrival(state,Departure.data.locations.pharmacy.map_id,Departure.data.locations.pharmacy.point_id).is_empty(),"completed farewell does not repeat")
	# Loading the outpost mid-story leaves Yunshu's first invitation queued.
	# Let it play and defer it before trying to open the task panel.
	await settle()
	var outing := MountainSideQuests.story(state,MountainSideQuests.YUNSHU)
	if outing.active=="invite" and not outing.deferred:
		for i in 35:
			if MountainSideQuests.choosing(state,MountainSideQuests.YUNSHU): break
			map._advance_dialogue()
		check(MountainSideQuests.choosing(state,MountainSideQuests.YUNSHU),"invitation can follow the farewell")
		map.mountain_side_controller.choices.get_child(1).pressed.emit()
		for i in 5:
			if not map.mountain_side_controller.owns_dialogue(): break
			map._advance_dialogue()
		check(MountainSideQuests.story(state,MountainSideQuests.YUNSHU).deferred,"defer the outing without accepting it")
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	await process_frame
	check(map.can_use_region_header_action(),"map controls return once the picture closes")
	map.set_task_open(true)
	map.task_screen.task_list.set_category("main")
	check(map.task_screen.task_list.ordered_entries().back().id==Departure.ID,"chapter order on main tab")
	map.task_screen.task_list.select_task(Departure.ID)
	await shot("task-partial")
	map.set_task_open(false)
	arrive(7)
	check(Departure.story(state).active=="town_guard" and Departure.data.town_pass.north_route in map.travel.blocked_routes,"N07 starts inspection")
	map._advance_dialogue()
	await switch_to("qingshizhen",7)
	check(Departure.story(state).active=="town_guard" and Departure.story(state).line==1,"inspection resumes")
	finish_departure()
	check(Departure.town_cleared(state) and Departure.data.town_pass.north_route not in map.travel.blocked_routes,"unlock route immediately")
	check(task_entry().stage_id=="road" and task_entry().objectives[3].completed and QuestTracking.targets(task_entry())[0].point_id==Departure.data.locations.gate.point_id,"mountain objective after inspection")
	# Verify old ordinary farewell content is retired without manufacturing history.
	for pair: Array in [["yesongnian","base.dialogue.yesongnian.story.departure"],["suqinghe","base.dialogue.suqinghe.story.depart"]]:
		var library := NpcDialogueLibrary.new()
		check(library.load_file("res://data/dialogues/"+pair[0]+".json").is_empty(),"ordinary library valid: "+pair[0])
		check(DialogueJournal.retired(state.narrative,library.segments[pair[1]]),"old farewell retired: "+pair[0])
	var known := after_mother.duplicate(true)
	known.narrative.flags[Departure.NAME_FLAG] = true
	known.quests[Departure.ID].done.append_array(["pharmacy","clinic"])
	check(state.restore(known).is_empty(),"known acquaintance fixture")
	check(MapLoadoutStore.save(state,path).is_empty(),"save known branch")
	await switch_to("qingshizhen",2)
	arrive(1)
	check(Departure.story(state).active=="outpost_known" and Departure.event("outpost_known",state).lines[0].begins_with("云舒"),"known person skips repeated introduction")
	finish_departure()
	check(Departure.story(state).token_received,"known version also records token")
	var result := {"checks":checks,"failures":failures,"directory":directory,"render":render}
	FileAccess.open(directory+"validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("QINGLAN_DEPARTURE "+JSON.stringify(result))
	map.deactivate_location(); map.free()
	quit(1 if failures else 0)
