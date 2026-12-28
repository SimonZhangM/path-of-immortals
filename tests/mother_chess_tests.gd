extends "res://tests/character_outings_tests.gd"
## Home conversation, one-line reply and the completed task card.
const ID := Q.CHESS
const MEAL := "base.dialogue.mother.home_meal"

func at_line(scene: String, index: int) -> bool:
	var saved := Q.story(state,ID)
	return saved.active==scene and saved.line==index

func key_space(echo := false) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.physical_keycode = KEY_SPACE
		key.pressed = down
		key.echo = down and echo
		root.push_input(key,true)

func home_chat() -> MapClinicDialog:
	check(map._try_start_event(map.travel.current_node_id,"click",true) and map.event_state.phase=="clinic","N05 opens home")
	var view: MapClinicDialog = map.clinic_dialog
	for index in 32:
		if not view._available_topic_indices().is_empty(): break
		view.request_continue()
	await settle()
	check(view._available_topic_indices().size()==3 and view.topic_buttons[2].text=="闲聊","original three topics")
	return view

func verify_picture(n: int, label: String) -> void:
	if render:
		await create_timer(0.65).timeout
		await shot(label)
	var picture: MapEventPicture = map.dialogue.picture
	check(picture.requested_visible and picture.illustration.texture.resource_path=="res://assets/map-event-z14-%d.png"%n,label)

func run() -> void:
	create_timer(75).timeout.connect(func(): quit(2))
	directory = "user://mother-chess-%d/"%Time.get_ticks_usec()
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
	var village: String = HomecomingQuest.data.home.map_id
	seed_quest_save(path,village,5)
	await switch_to("baishacun",5)
	if not map.startup_error.is_empty(): quit(1); return
	check(Q.configuration_error().is_empty(),"story config")
	var fixture := state.snapshot()
	fixture.quests.erase(ID)
	fixture.growth.realm = 1
	fixture.growth.layer = 1
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	fixture.quests[HomecomingQuest.ID].merge({"accepted_location":HomecomingQuest.data.shop.map_id,"letter_received":true,"home_reunited":true,"guidance_completed":true},true)
	for flag in [HomecomingQuest.FIRST_QI_FLAG,HomecomingQuest.PREPARATION_FLAG,HomecomingQuest.COMPLETED_FLAG]: fixture.narrative.flags[flag] = true
	var chapter: Dictionary = fixture.quests[D.ID]
	chapter.accepted_location = D.data.accepted_location
	chapter.token_received = true
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration"]
	check(state.restore(fixture).is_empty() and Q.story(state,ID)==Q.initial() and not Q.available(state,ID),"old save and residence gate")
	chapter.done.append("residence")
	check(state.restore(fixture).is_empty() and not Q.available(state,ID),"settling alone cannot start chess")
	check(not Q.command(state,path,ID,"begin","door").is_empty(),"no chess before writing home")
	var early := await home_chat()
	check(not Q.chess_chat_ready(state,early.library),"ordinary chat is still available before writing")
	map._close_clinic()
	check(Q.interaction(state,village,HomecomingQuest.data.home.point_id,true).is_empty() and entry(ID).is_empty(),"no automatic task")
	var settled := state.snapshot()
	for letter: String in ["desk","trial"]:
		var meal := settled.duplicate(true)
		var main: Dictionary = meal.quests[D.ID]
		main.done.append("letters")
		main.visited_peaks = D.data.exploration.peaks.map(func(p): return p.id)
		main.letter_topic = letter
		check(state.restore(meal).is_empty() and not Q.available(state,ID),"meal takes priority "+letter)
		check(map._try_start_event(map.travel.current_node_id,"click",true) and map.event_state.phase=="clinic","first home visit after letters")
		var view: MapClinicDialog = map.clinic_dialog
		check(view._view.can_continue and view._view.rows[-1].segment_id==MEAL and "信" in view._view.rows[-1].text and view._available_topic_indices().is_empty(),"meal starts before chat or chess")
		check(not Q.command(state,path,ID,"begin","door").is_empty(),"opening the meal does not unlock chess")
		for i in 30:
			if not view._view.can_continue: break
			view.request_continue()
		check(HomecomingQuest.topic_done(state,"home_meal") and not Q.chess_chat_ready(state,view.library),"meal does not chain")
		map._close_clinic()
		var copy := MapLoadoutStore.candidate(state)
		check(copy.error.is_empty() and not Q.available(copy.state,ID),"reload same visit cannot bypass meal")
		state.set_map_location(village,village+".point.n04")
		state.set_map_location(village,HomecomingQuest.data.home.point_id)
		check(Q.available(state,ID),"return from another node")
	var legacy := settled.duplicate(true)
	legacy.quests[ID].merge({"accepted_location":Q.data.quests[ID].accepted_location,"done":["door"]},true)
	var old := MapLoadoutStore.candidate(state)
	check(old.error.is_empty() and old.state.restore(legacy).is_empty() and Q.scene_ready(old.state,ID,"seat"),"an older game between the two scenes can still continue")
	var home := await home_chat()
	var rewards := state.granted_rewards.duplicate(true)
	var xp := int(state.growth.experience)
	var day := WorldCalendar.current_day(state.calendar)
	check(Q.chess_chat_ready(state,home.library),"mother chat available")
	if render: home._activate_topic(2)
	else: await click(home.topic_buttons[2])
	check(at_line("door",0) and not home.visible,"manual chat opens the story")
	if not at_line("door",0): quit(1); return
	var first := Q.current_event(state,ID)
	check("陪你赶海" in DialogueJournal.render_event_line(first,9,state.narrative) and "替你多捡" in first.lines[9],"door gender variant")
	for i in 16: map._advance_dialogue()
	check(at_line("door",16) and first.lines[16]=="那我明儿还是去赶海吧。","last line at the threshold")
	await verify_picture(1,"door")
	map._advance_dialogue()
	var seat := Q.current_event(state,ID)
	check(at_line("seat",0) and seat.lines[0].begins_with("（笑着拍了拍身边的小凳。）") and map.dialogue.speaker_name.text=="母亲","change on the stool line")
	check("屋里太静" in DialogueJournal.render_event_line(seat,1,state.narrative) and "怕你一个人" in seat.lines[1],"seat gender variant")
	await verify_picture(2,"stool")
	await switch_to("baishacun",5)
	check(at_line("seat",0) and map.dialogue.picture.illustration.texture.resource_path=="res://assets/map-event-z14-2.png","second scene restored at the first line")
	for i in 8: map._advance_dialogue()
	var controller = map.mountain_side_controller
	check(at_line("seat",8) and map.event_state.phase=="dialogue_paused","sit beside mother")
	if not at_line("seat",8): quit(1); return
	key_space()
	map._advance_dialogue()
	check(at_line("seat",8) and not Q.command(state,path,ID,"advance").is_empty(),"early key and generic advance blocked")
	check(controller.reply_row.visible and controller.reply_row.get_child_count()==1 and controller.reply_row.get_child(0).text=="娘，你怎么赢的呀？","one reply")
	await create_timer(0.65).timeout
	key_space(true)
	check(at_line("seat",8),"held key never answers")
	await shot("reply")
	if not render:
		var cursor := state.snapshot()
		await click(controller.reply_row.get_child(0))
		check(at_line("seat",9),"fresh mouse click answers exactly once")
		check(state.restore(cursor).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"restore unanswered copy")
	await switch_to("baishacun",5)
	check(at_line("seat",8) and map.mountain_side_controller.reply_row.visible,"unanswered prompt restored")
	await create_timer(0.4).timeout
	key_space()
	check(at_line("seat",9) and not map.mountain_side_controller.reply_row.visible and seat.line_speakers[9]=="base.map_player.chen_yu","space goes directly to the hidden pebble")
	map._advance_dialogue()
	check(at_line("seat",10) and not Q.completed(state,ID) and map.dialogue.speaker_name.text=="母亲","last words before completion")
	check(state.growth.experience==xp,"asking mother is not completion")
	await verify_picture(2,"ending")
	map._advance_dialogue()
	check(map.reward_dialog.visible and map.reward_dialog.card.quantity_label.text=="+10" and state.growth.experience==xp,"chess receipt before payment")
	map._accept_reward()
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	await settle()
	var row := entry(ID)
	check(Q.completed(state,ID) and row.category=="character" and row.stage_id=="completed" and row.people[0].name=="母亲" and row.rewards.size()==1 and row.rewards[0].kind=="experience" and row.rewards[0].quantity==10 and QuestTracking.targets(row).is_empty(),"one completed memory")
	check(state.growth.experience==xp+10 and not map.reward_dialog.visible,"experience awarded after confirmation")
	check(day==WorldCalendar.current_day(state.calendar) and rewards==state.granted_rewards,"no item reward or day cost")
	check(MapLoadoutStore.load_into(state,path).is_empty() and state.growth.experience==xp+10,"saved together with the memory")
	map.set_task_open(true)
	if not map.is_task_open(): check(false,"open task panel"); quit(1); return
	map.task_screen.sidebar.select_category("character")
	map.task_screen.task_list.select_task(ID)
	check(map.task_screen.task_list.selected_task_id==ID,"task card registered")
	await shot("panel")
	map.set_task_open(false)
	home = await home_chat()
	home._activate_topic(2)
	check(map.event_state.phase=="clinic" and not Q.chess_chat_ready(state,home.library),"normal chat after completion")
	check(state.growth.experience==xp+10,"chat cannot pay a second time")
	map._close_clinic()
	print("MOTHER_CHESS ",checks," checks, ",failures," failures ",directory)
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
