extends "res://tests/character_outings_tests.gd"
## Follow the counter topic through the real shop, story controller and journal.
const BOAT := Q.BOAT
const KNOWS := "base.story.xieyunshu.knows_joined"
const NPC := "base.npc.xieyunshu"
const COUNTER := "base.map.quyu.qingshizhen.point.n01"
const BRIDGE := "base.map.quyu.qingshizhen.point.n20"

func press_key(code: Key) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		root.push_input(key,true)

func check_picture(number: int) -> void:
	var picture: MapEventPicture = map.dialogue.picture
	check(picture.requested_visible and picture.illustration.texture!=null and picture.illustration.texture.resource_path=="res://assets/map-event-z13-%d.png"%number,"illustration %d"%number)

func topics() -> MapClinicDialog:
	if map.event_state.phase!="shop": check(map._try_start_event(COUNTER,"click",true),"open counter")
	var view: MapClinicDialog = map.shop_dialog.conversation_view
	check(view!=null and not map.event_state.phase=="dialogue","normal counter chat")
	if view==null: return null
	for i in 32:
		if not (view.playback.is_revealing() or view._view.can_continue or view._waiting_to_open_topics()): break
		view.request_continue()
	await settle()
	return view

func close_picture() -> void:
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	await settle()

func scene_shot(label: String) -> void:
	if render:
		await create_timer(0.65).timeout
		await shot(label)

func at_scene(key: String, line: int) -> bool:
	var s := Q.story(state,BOAT)
	return s.active==key and s.line==line

func run() -> void:
	create_timer(80).timeout.connect(func(): quit(2))
	directory = "user://boat-%d/"%Time.get_ticks_usec()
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
	seed_quest_save(path,RiverQuest.TOWN,2)
	await switch_to("qingshizhen",2)
	if not map.startup_error.is_empty(): quit(1); return
	check(Q.configuration_error().is_empty(),"story data")
	var fixture := state.snapshot()
	fixture.quests.erase(BOAT)
	fixture.growth.realm = 1
	fixture.growth.layer = 1
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	var chapter: Dictionary = fixture.quests[D.ID]
	chapter.accepted_location = D.data.accepted_location
	chapter.token_received = true
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration"]
	fixture.narrative.flags["base.story.xieyunshu.name_known"] = true
	fixture.narrative.flags[KNOWS] = true
	var tree: Dictionary = fixture.quests[Q.YUNSHU]
	tree.accepted_location = Q.data.quests[Q.YUNSHU].accepted_location
	tree.outing_started = true
	tree.done = ["invite","tree","wish","return"]
	check(state.restore(fixture).is_empty() and Q.story(state,BOAT)==Q.initial() and not Q.available(state,BOAT),"old save before settling")
	chapter.done.append("residence")
	tree.done.pop_back()
	check(state.restore(fixture).is_empty() and not Q.available(state,BOAT),"tree return required")
	tree.done.append("return")
	fixture.narrative.flags.erase(KNOWS)
	check(state.restore(fixture).is_empty() and not Q.available(state,BOAT),"town arrival is not a reunion")
	arrive(1)
	check(Q.story(state,BOAT).active.is_empty() and entry(BOAT).is_empty(),"no auto invitation")
	var view := await topics()
	check(state.narrative.flags.get(KNOWS,false) and view!=null and view._available_topic_indices().size()==4,"reunion unlocks extra topic in same visit")
	if view==null or view._available_topic_indices().size()!=4:
		quit(1); return
	check(view.topic_buttons[3].text=="柜台上的核桃壳" and COUNTER in Q.marker_points(state,RiverQuest.TOWN),"counter topic and yellow marker")
	await shot("counter")
	var ready := state.snapshot()
	var impossible := ready.duplicate(true)
	impossible.quests[Q.YUNSHU].done.pop_back()
	impossible.quests[BOAT].accepted_location = Q.data.quests[BOAT].accepted_location
	check(not Q.valid_companions(impossible.quests),"boat cannot precede the return from the tree")
	for other: String in [Q.QINGHE,Q.NAME]:
		var busy := ready.duplicate(true)
		var task: Dictionary = busy.quests[other]
		task.accepted_location = Q.data.quests[other].accepted_location
		if other==Q.NAME: task.done = ["intro","help"]
		else:
			task.done = ["invite"]
			task.outing_started = true
		check(state.restore(busy).is_empty() and Q.counter_topic(state).is_empty(),"other outing blocks boat "+other)
	check(state.restore(ready).is_empty(),"return to free counter")
	var coins := state.spirit_stones
	var rewards := state.granted_rewards.duplicate(true)
	var xp := int(state.growth.experience)
	var day := WorldCalendar.current_day(state.calendar)
	if render: view._activate_topic(3)
	else: await click(view.topic_buttons[3])
	check(at_scene("invite",0) and not map.shop_dialog.visible,"topic opens story")
	if not at_scene("invite",0): quit(1); return
	check_picture(1)
	var invite := Q.current_event(state,BOAT)
	check("师妹" in DialogueJournal.render_event_line(invite,1,state.narrative) and "一本正经" in DialogueJournal.render_event_line(invite,2,state.narrative),"female address and response")
	var male := state.narrative.duplicate(true)
	male.identity.gender = "male"
	check("师弟" in DialogueJournal.render_event_line(invite,1,male) and "吩咐" in DialogueJournal.render_event_line(invite,2,male),"male address and response")
	until_choice(BOAT)
	await create_timer(0.6).timeout
	check(map.mountain_side_controller.choices.get_child(0).has_focus(),"first choice focused")
	await shot("invite")
	press_key(KEY_RIGHT)
	press_key(KEY_SPACE)
	check(Q.story(state,BOAT).deferred and entry(BOAT).is_empty() and not Q.xie_away(state),"defer without leaving or accepting")
	finish_deferral()
	await close_picture()
	for again in 2:
		view = await topics()
		check(view!=null and view._available_topic_indices().size()==4,"reopen shop after deferral")
		press_key(KEY_LEFT)
		check(view._topic_cursor==3,"last topic reached from first")
		press_key(KEY_SPACE)
		check(Q.choosing(state,BOAT) and Q.current_event(state,BOAT).lines[Q.story(state,BOAT).line]=="来接货啦？船还在呢。","keyboard reinvite")
		if not Q.choosing(state,BOAT):
			print(map.event_state.phase," ",Q.story(state,BOAT)," ",map.dialogue.speaker_name.text)
			quit(1); return
		await create_timer(0.6).timeout
		if again==0:
			press_key(KEY_RIGHT)
			press_key(KEY_SPACE)
			check(Q.current_event(state,BOAT).defer_speakers==[NPC] and Q.current_event(state,BOAT).defer_lines==["好，我先收着。"],"brief deferral belongs to Yunshu")
			finish_deferral()
			await close_picture()
		else: press_key(KEY_SPACE)
	check(Q.xie_away(state) and Q.accepted(state,BOAT),"Gu takes over at acceptance")
	finish_outing_scene(BOAT,"invite")
	await close_picture()
	check(QuestTracking.targets(entry(BOAT)).size()==1 and QuestTracking.targets(entry(BOAT))[0].point_id==BRIDGE and entry(BOAT).objectives.size()==1,"only bridge is pending")
	check(not Q.scene_ready(state,Q.QINGHE,"invite") and not Q.available(state,Q.NAME),"cannot start another outing")
	check(map._try_start_event(COUNTER,"click",true) and map.shop_dialog.conversation_view==null and map.shop_dialog.craft_tab.visible,"Gu serves early return")
	map._close_shop()
	var prior := state.snapshot()
	var pending := prior.duplicate(true)
	pending.quests[Q.NAME].accepted_location = Q.data.quests[Q.NAME].accepted_location
	pending.quests[Q.NAME].done = ["intro"]
	check(state.restore(pending).is_empty() and QuestTracking.targets(entry(Q.NAME))==QuestTracking.targets(entry(BOAT)),"pending help follows the boat to N20")
	check(state.restore(prior).is_empty(),"restore without the alley request")
	state.set_map_location(RiverQuest.TOWN,BRIDGE)
	check(Q.opening_event(state,BOAT,"bridge").lines[30].begins_with("我小时候"),"unheard childhood story")
	var journal: Dictionary = state.narrative.npcs[NPC]
	journal.done.append("base.dialogue.xieyunshu.visit.07")
	check(Q.opening_event(state,BOAT,"bridge").lines[30].begins_with("还记得") and Q.opening_event(state,BOAT,"bridge").lines[31].begins_with("记得"),"heard childhood dialogue remembered")
	check(state.restore(prior).is_empty(),"restore before bridge")
	arrive(20)
	check(at_scene("bridge",0),"bridge starts at N20")
	check_picture(2)
	await scene_shot("launch")
	for i in 21: map._advance_dialogue()
	check_picture(2)
	map._advance_dialogue()
	check_picture(3)
	await scene_shot("catch")
	await switch_to("qingshizhen",20)
	check(at_scene("bridge",22),"reload keeps the bridge cursor")
	check_picture(3)
	finish_outing_scene(BOAT,"bridge")
	await close_picture()
	check(QuestTracking.targets(entry(BOAT))[0].point_id==COUNTER and Q.xie_away(state),"return target and Gu still covering")
	arrive(1)
	check_picture(4)
	for i in 9: map._advance_dialogue()
	check(at_scene("return",9) and Q.xie_away(state) and not Q.completed(state,BOAT),"reading the three circles")
	await scene_shot("return")
	check(not Q.command(state,directory+"missing/save.json",BOAT,"advance").is_empty() and Q.xie_away(state),"failed last write keeps Gu")
	check(state.growth.experience==xp and entry(BOAT).rewards[0].quantity==20,"failed last write leaves experience pending")
	var capped: MapLoadoutState = MapLoadoutStore.candidate(state).state
	capped.growth.experience = CultivationGrowth.MAX_EXPERIENCE-1
	check(Q.command(capped,directory+"cap.json",BOAT,"advance").is_empty() and Q.command(capped,directory+"cap.json",BOAT,"accept").is_empty() and Q.completed(capped,BOAT) and capped.growth.experience==CultivationGrowth.MAX_EXPERIENCE,"experience cap does not block the return")
	map._advance_dialogue()
	check(map.reward_dialog.visible and state.growth.experience==xp and Q.xie_away(state) and map.reward_dialog.card.quantity_label.text=="+20","boat receipt before settlement")
	map._accept_reward()
	await close_picture()
	var completed := entry(BOAT)
	check(completed.category=="character" and completed.stage_id=="completed" and completed.rewards.size()==1 and completed.rewards[0].kind=="experience" and completed.rewards[0].quantity==20 and "三声谢掌柜" in completed.summary,"complete journal")
	check(state.growth.experience==xp+20 and not map.reward_dialog.visible,"return awards experience")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Q.command(state,path,BOAT,"advance").is_empty() and state.growth.experience==xp+20,"no duplicate experience on reload")
	check(state.spirit_stones==coins and WorldCalendar.current_day(state.calendar)==day and state.granted_rewards==rewards,"no time, currency or item change")
	check(Q.completed(state,BOAT) and not Q.xie_away(state) and Q.counter_topic(state).is_empty() and COUNTER not in Q.marker_points(state,RiverQuest.TOWN),"once only and back on duty")
	view = await topics()
	check(view!=null and view._available_topic_indices().size()==3,"three regular topics restored")
	map._close_shop()
	map.set_task_open(true)
	if not map.is_task_open(): check(false,"task journal opens"); quit(1); return
	map.task_screen.sidebar.select_category("character")
	map.task_screen.task_list.select_task(BOAT)
	check(map.task_screen.task_list.selected_task_id==BOAT,"select completed boat story in task panel")
	await scene_shot("journal")
	map.set_task_open(false)
	print("YUNSHU_BOAT ",checks," checks, ",failures," failures ",directory)
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
