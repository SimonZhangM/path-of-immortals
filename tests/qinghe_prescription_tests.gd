extends "res://tests/character_outings_tests.gd"
## Two independent clinic stories, the shop visit and their shared opening.
const ID := Q.PRESCRIPTION
const TOWN := RiverQuest.TOWN

func open_topic(label: String) -> bool:
	if not map.event_state.is_active(): map._try_start_event(map.travel.current_node_id,"click",true)
	check(map.event_state.phase=="clinic","clinic opens, actual "+map.event_state.phase)
	if map.event_state.phase!="clinic": return false
	var view: MapClinicDialog = map.clinic_dialog
	for i in 32:
		if not view._available_topic_indices().is_empty(): break
		view.request_continue()
	await settle()
	check(view._available_topic_indices()==[0,1,2,3] and view.topic_buttons[3].text==label,"fourth clinic topic "+label)
	if view._available_topic_indices().size()!=4: return false
	if label=="诊桌旁的动静": await shot("clinic")
	await click(view.topic_buttons[3])
	await settle()
	check(Q.story(state,ID).active=="invite" and not Q.story(state,ID).deferred,"start "+label)
	return Q.story(state,ID).active=="invite" and not Q.story(state,ID).deferred

func picture(n: int) -> void:
	if render:
		await create_timer(0.6).timeout
		await shot("story%d"%n)
	var view: MapEventPicture = map.dialogue.picture
	check(view.requested_visible and view.illustration.texture.resource_path=="res://assets/map-event-z15-%d.png"%n,"story picture %d"%n)

func check_report_day(shop: Dictionary) -> void:
	var later := shop.duplicate(true)
	WorldCalendar.advance(later.calendar,1,"test")
	var test_state: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(test_state.restore(later).is_empty(),"tomorrow at shop")
	test_state.set_map_location(TOWN,TOWN+".point.n32")
	check(Q.command(test_state,directory+"late.json",ID,"begin","report").is_empty() and Q.story(test_state,ID).variant=="late","A Mao has already visited")
	check("阿茂来过了" in Q.current_event(test_state,ID).lines[0] and Q.current_event(test_state,ID).female_lines.is_empty(),"late variant keeps its own replies")

func after_settling(fixture: Dictionary) -> Dictionary:
	fixture.growth.realm = 1
	fixture.growth.layer = 1
	fixture.quests[HomecomingQuest.ID].merge({"accepted_location":HomecomingQuest.data.shop.map_id,"letter_received":true,"home_reunited":true,"guidance_completed":true},true)
	for flag in [HomecomingQuest.FIRST_QI_FLAG,HomecomingQuest.PREPARATION_FLAG,HomecomingQuest.COMPLETED_FLAG]: fixture.narrative.flags[flag] = true
	var chapter: Dictionary = fixture.quests[D.ID]
	chapter.accepted_location = D.data.accepted_location
	chapter.token_received = true
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration"]
	chapter.done.append("residence")
	fixture.narrative.flags["base.story.suqinghe.return_visit"] = true
	return fixture

func check_invitation() -> void:
	var fixture := after_settling(state.snapshot())
	var chapter: Dictionary = fixture.quests[D.ID]
	chapter.done.append("letters")
	chapter.visited_peaks = D.data.exploration.peaks.map(func(p): return p.id)
	check(state.restore(fixture).is_empty() and not Q.scene_ready(state,Q.QINGHE,"invite"),"letters take priority despite a previous visit")
	check(map._try_start_event(map.travel.current_node_id,"click",true) and map.event_state.phase=="clinic","N32 starts the letter conversation")
	var view: MapClinicDialog = map.clinic_dialog
	check(view._view.can_continue and view._view.rows[-1].segment_id==Q.CLINIC_LETTER and view._available_topic_indices().is_empty(),"reunion starts before other topics")
	check(view.herb_quest_button.visible and view.herb_quest_button.disabled,"herb hand-in waits for the letter")
	check(not HerbQuest.command(state,path,"begin","missing").is_empty(),"direct herb command respects the same priority")
	map._begin_herb_delivery()
	check(map.event_state.phase=="clinic" and HerbQuest.story(state).active.is_empty(),"delivery cannot interrupt the reunion")
	for i in 20:
		if not view._view.can_continue: break
		view.request_continue()
	check(not Q.clinic_letter_pending(state) and not view._available_topic_indices().is_empty(),"regular topics return after the letter")
	check(not view.herb_quest_button.disabled,"herb hand-in restored after the last line")
	map._close_clinic()
	check(Q.available(state,Q.QINGHE) and Q._variant(state,Q.QINGHE,"invite")=="empty_cart","recall the empty cart")
	check(map._try_start_event(map.travel.current_node_id,"click",true),"invite on new interaction")
	until_choice(Q.QINGHE)
	check(Q.story(state,Q.QINGHE).line==6 and Q.story(state,Q.QINGHE).variant=="empty_cart","variant choice comes after the callback")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Q.choosing(state,Q.QINGHE),"load choice after extra lines")
	map.mountain_side_controller._on_choice_pressed(0)
	finish_outing_scene(Q.QINGHE,"invite")
	check(Q.outing_away(state,Q.QINGHE) and Q.completed(state,ID),"walk and completed record coexist")

func run() -> void:
	create_timer(75).timeout.connect(func(): quit(2))
	directory = "user://qinghe-prescription-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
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
	seed_quest_save(path,TOWN,2)
	await switch_to("qingshizhen",2)
	if not map.startup_error.is_empty(): quit(1); return
	check(Q.configuration_error().is_empty(),"story config")
	var fixture := state.snapshot()
	fixture.quests.erase(ID)
	fixture.quests[HerbQuest.ID].accepted_location = TOWN
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	check(state.restore(fixture).is_empty() and Q.story(state,ID)==Q.initial() and not Q.available(state,ID),"legacy save, rescue pending")
	var day := WorldCalendar.current_day(state.calendar)
	fixture.quests[MerchantRoadQuest.ID].merge({"accepted_location":TOWN,"stage":"completed","accepted_at":day,"updated_at":day,"town_talk_done":true},true)
	check(state.restore(fixture).is_empty(),"shop reopened")
	WorldCalendar.advance(state.calendar,4,"test")
	var clinic := TOWN+".point.n32"
	check(not Q.available(state,ID) and clinic not in Q.marker_points(state,TOWN),"too early at D+4")
	WorldCalendar.advance(state.calendar,1,"test")
	check(Q.available(state,ID) and clinic in Q.marker_points(state,TOWN) and not Q.available(state,Q.QINGHE),"D+5 before joining")
	var late := after_settling(state.snapshot())
	late.map_location = Q.data.quests[ID].scenes.invite.location.duplicate()
	var post_sect: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(post_sect.restore(late).is_empty() and Q.clinic_topic(post_sect).is_empty(),"leave the first visit for the reunion")
	late.narrative.flags[Q.QINGHE_MET] = true
	check(post_sect.restore(late).is_empty() and Q.clinic_topic(post_sect).get("id")==ID,"can still meet A Mao after joining")
	arrive(32)
	if not await open_topic("诊桌旁的动静"): quit(1); return
	map._advance_dialogue()
	await picture(1)
	until_choice(ID)
	await settle()
	var before := state.snapshot()
	check(not Q.command(state,directory+"missing/fail.json",ID,"agree").is_empty() and state.snapshot()==before,"failed save keeps choice")
	var immediate: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(immediate.restore(before).is_empty() and Q.command(immediate,directory+"accept.json",ID,"agree").is_empty(),"immediate acceptance")
	for i in 2: check(Q.command(immediate,directory+"accept.json",ID,"advance").is_empty(),"A Mao answers before leaving")
	check(Q.accepted(immediate,ID) and Q.scene_ready(immediate,ID,"shop"),"immediate shop objective")
	await click(map.mountain_side_controller.choices.get_child(1))
	finish_deferral()
	check(Q.story(state,ID).deferred and entry(ID).is_empty(),"declined is unlisted")
	check(MapLoadoutStore.load_into(state,path).is_empty(),"reload deferral")
	for i in 2:
		if not await open_topic("阿茂的事"): quit(1); return
		check(Q.choosing(state,ID) and Q.current_event(state,ID).illustration.is_empty(),"Qinghe alone renews offer")
		if i==0:
			map.mountain_side_controller._on_choice_pressed(1)
			finish_deferral()
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	map.mountain_side_controller.handle_choice_input(key)
	check(Q.accepted(state,ID) and Q.story(state,ID).active.is_empty(),"space accepts without replay")
	if not Q.accepted(state,ID): quit(1); return
	check(QuestTracking.targets(entry(ID))[0].point_id.ends_with("n16"),"first target shop")
	if render:
		if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
		await settle()
		map.set_task_open(true)
		map.task_screen.sidebar.select_category("character")
		map.task_screen.task_list.select_task(ID)
		await shot("active")
		map.set_task_open(false)
	arrive(16)
	check(Q.story(state,ID).active=="shop" and not map.dialogue.picture.requested_visible,"picture waits for the shout")
	map._advance_dialogue()
	await picture(2)
	finish_outing_scene(ID,"shop")
	check_report_day(state.snapshot())
	check(QuestTracking.targets(entry(ID))[0].point_id==clinic,"return to clinic")
	arrive(32)
	check(not map.event_state.is_active() and map._try_start_event(clinic,"click",true),"manual report")
	check(Q.story(state,ID).active=="report" and Q.story(state,ID).variant.is_empty(),"same day report")
	await picture(3)
	finish_outing_scene(ID,"report")
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	await settle()
	check(MapLoadoutStore.load_into(state,path).is_empty(),"reload after report")
	check(not Q.scene_ready(state,ID,"followup") and QuestTracking.targets(entry(ID)).is_empty() and entry(ID).objectives[-1].id=="waiting","no same-day follow-up or route")
	check(entry(ID).introductions.active==Q.data.quests[ID].report_summary,"waiting note replaces spent objective")
	var waiting := state.snapshot()
	state.set_map_location(TOWN,TOWN+".point.n02")
	check(not Q.scene_ready(state,ID,"followup"),"local walk is not a return")
	state.set_map_location(HomecomingQuest.data.home.map_id,HomecomingQuest.data.home.point_id)
	state.set_map_location(TOWN,clinic)
	check(Q.scene_ready(state,ID,"followup"),"return on same day")
	var settled := after_settling(state.snapshot())
	check(state.restore(settled).is_empty(),"both stories at clinic")
	check(Q.interaction(state,TOWN,clinic).is_empty() and Q.interaction(state,TOWN,clinic,true).get("id")==ID,"follow-up before automatic outing")
	var postponed: Dictionary = settled.quests[Q.QINGHE]
	var invite: Dictionary = Q.data.quests[Q.QINGHE].scenes.invite
	postponed.merge({"accepted_location":Q.data.quests[Q.QINGHE].accepted_location,"active":"invite","location":invite.location,"variant":"returned","line":invite.choice_line,"deferred":true},true)
	check(state.restore(settled).is_empty() and Q.interaction(state,TOWN,clinic,true).get("id")==ID,"follow-up before a deferred invitation")
	check(state.restore(waiting).is_empty(),"restore waiting day")
	WorldCalendar.advance(state.calendar,1,"test")
	check(Q.scene_ready(state,ID,"followup") and QuestTracking.targets(entry(ID))[0].point_id==clinic,"next day in town")
	check(map._try_start_event(clinic,"click",true) and Q.story(state,ID).active=="followup","manual follow-up")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Q.scene_ready(state,ID,"followup") and entry(ID).objectives[-1].id=="followup","resume in-progress follow-up without resetting the wait")
	await picture(4)
	for i in 13: map._advance_dialogue()
	check(not map.dialogue.picture.requested_visible,"picture leaves with A Mao")
	finish_outing_scene(ID,"followup")
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	await settle()
	var row := entry(ID)
	check(Q.completed(state,ID) and row.category=="character" and row.stage_id=="completed" and row.people[1].name=="阿茂" and QuestTracking.targets(row).is_empty(),"complete task card")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Q.clinic_topic(state).is_empty() and Q.completed(state,ID),"no repeat")
	map.set_task_open(true)
	if not map.is_task_open(): check(false,"open task panel"); quit(1); return
	map.task_screen.sidebar.select_category("character")
	map.task_screen.task_list.select_task(ID)
	check(map.task_screen.task_list.selected_task_id==ID,"task panel selection")
	await shot("panel")
	map.set_task_open(false)
	check_invitation()
	print("QINGHE_PRESCRIPTION ",checks," checks, ",failures," failures ",directory)
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
