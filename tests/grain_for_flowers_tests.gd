extends "res://tests/mountain_side_quests_tests.gd"

const AREA := "base.map.quyu.qingheyuan"
const YARD := AREA+".point.n11"
const FIELD := AREA+".point.n17"

func to_choice(scene: String) -> void:
	for i in 18:
		if Q.choosing(state,Q.GRAIN) or not map.mountain_side_controller.owns_dialogue(): break
		map._advance_dialogue()
	check(Q.story(state,Q.GRAIN).active==scene and map.mountain_side_controller.choices.visible,"choice in "+scene)

func take_picture(label: String) -> void:
	if not render: return
	await create_timer(0.65).timeout
	await shot(label)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/grain-for-flowers-20261215/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,AREA,11)
	await switch_to("qingheyuan",11)
	if not map.startup_error.is_empty(): quit(1); return
	var fixture := state.snapshot()
	fixture.quests.erase(Q.GRAIN)
	check(state.restore(fixture)=="" and Q.story(state,Q.GRAIN)==Q.initial(),"legacy save starts untouched")
	check(Q.interaction(state,AREA,YARD,true).is_empty() and Q.marker_points(state,AREA).is_empty(),"locked until river closing")
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	check(state.restore(fixture)=="" and Q.marker_points(state,AREA)==[YARD],"only yard opens")
	arrive(11)
	check(map.event_state.current_speaker_id()=="base.npc.luoqiuniang.unknown" and map.dialogue.picture.visible,"unnamed woman and yard picture")
	await take_picture("yard")
	to_choice("invite")
	map.mountain_side_controller._on_choice_pressed(1)
	map._advance_dialogue()
	check(side_entry(Q.GRAIN).is_empty() and Q.interaction(state,AREA,YARD).is_empty(),"no quest or automatic invitation when deferred")
	check(map._try_start_event(YARD,"click",true) and Q.current_event(state,Q.GRAIN).lines[12].begins_with("还惦记"),"short manual re-invitation")
	map.mountain_side_controller._on_choice_pressed(0)
	check(not Q.accepted(state,Q.GRAIN),"introduction before acceptance")
	finish_side(Q.GRAIN)
	var entry := side_entry(Q.GRAIN)
	check(entry.get("has_locked_next",false) and entry.objectives.size()==1 and entry.objectives[0].id=="observe","only first objective visible")
	if entry.is_empty(): quit(1); return
	check(entry.people[0].name=="罗秋娘" and entry.rewards[0].item_id==Q.data.quests[Q.GRAIN].item_id and entry.rewards[0].quantity==2,"person and reward")
	map.set_task_open(true)
	map.task_screen.task_list.select_task(Q.GRAIN)
	await take_picture("task")
	map.set_task_open(false)
	state.quest_tracking.ids = [Q.GRAIN]
	var accepted := state.snapshot()
	var herb: Dictionary = map.event_registry.events[map.event_registry.by_point[FIELD]]
	for mode in ["pending","depleted","regrown","fresh"]:
		check(state.restore(accepted)=="","restore observation "+mode)
		if mode!="fresh":
			check(MapGatheringRewards.prepare(state,herb,"base.gathering.quick",path,RandomNumberGenerator.new())=="","prepare harvest")
		if mode in ["depleted","regrown"]:
			check(MapGatheringRewards.claim(state,herb,path)=="" and MapGatheringRewards.depleted(state,herb),"claimed harvest")
			check(not map.event_state.target_available(FIELD),"ordinary gathering target unavailable")
		if mode=="regrown":
			var later := state.snapshot()
			check(WorldCalendar.advance(later.calendar,MapRespawnRules.gathering_days(),"test")=="" and state.restore(later)=="","harvest recovers while tracked")
			check(map.event_state.target_available(FIELD) and not map.mountain_side_controller.signs.entries[FIELD].original.visible,"only the story sign shows on regrowth")
		var offers := state.gathering_offers.duplicate(true)
		check(map.quest_tracker_controller._available_markers(side_entry(Q.GRAIN)).size()==1 and map.mountain_side_controller.signs.entries[FIELD].overlay.visible,"story sign and tracking "+mode)
		arrive(17)
		check(Q.story(state,Q.GRAIN).active=="observe" and map.dialogue.picture.visible,"observe before gathering "+mode)
		finish_side(Q.GRAIN)
		check(offers==state.gathering_offers and not map.mountain_side_controller.signs.entries[FIELD].overlay.visible,"observation leaves harvest intact and removes sign")
		if mode in ["fresh","regrown"]:
			check(map.mountain_side_controller.signs.entries[FIELD].original.visible,"available herb sign returns")
			check(map.event_state.phase=="gathering","fresh harvest introduced after observation")
			map._cancel_gathering()
			arrive(17)
			check(not map.event_state.is_active(),"introduction once per harvest")
		else:
			check(not map.event_state.is_active(),"no duplicate harvesting "+mode)
		if mode=="pending":
			check(MapGatheringRewards.pending(state,herb)==offers[herb.id],"exact pending roll survives")
		if mode=="depleted":
			check(not map.mountain_side_controller.signs.entries[FIELD].original.visible,"depleted sign stays hidden")
	entry = side_entry(Q.GRAIN)
	check(entry.objectives.size()==2 and entry.objectives[0].completed and not entry.has_locked_next and QuestTracking.targets(entry)[0].point_id==YARD,"return to the yard")
	check(entry.introductions.active.contains("红绒"),"second introduction")
	arrive(11)
	to_choice("trade")
	await take_picture("trial")
	var trial := state.snapshot()
	check(not isolated_command(Q.GRAIN,"defer").is_empty(),"trial is not a deferrable invitation")
	var trade: Dictionary = Q.data.quests[Q.GRAIN].scenes.trade
	var first := int(trade.choice_line)+1
	check(trade.variants.grain.lines[0]!=trade.variants.wool.lines[0],"different opening actions for the two trials")
	for index in 2:
		if index==1:
			check(state.restore(trial)=="" and MapLoadoutStore.save(state,path)=="","second trial fixture")
			await switch_to("qingheyuan",11)
		var branch: String = ["grain","wool"][index]
		map.mountain_side_controller._on_choice_pressed(index)
		var expected: Dictionary = trade.variants[branch]
		var event := Q.current_event(state,Q.GRAIN)
		var after: int = first+expected.lines.size()
		check(Q.story(state,Q.GRAIN).variant==branch and event.lines.slice(first,after)==expected.lines and event.line_speakers.slice(first,after)==expected.line_speakers,"distinct trial "+branch)
		check(event.lines.slice(after)==trade.lines.slice(first) and event.transfer.line==event.lines.size()-1,"shared ending before receipt "+branch)
		await switch_to("qingheyuan",11)
		check(Q.story(state,Q.GRAIN).variant==branch and Q.story(state,Q.GRAIN).line==first,"resume trial "+branch)
		finish_side(Q.GRAIN,false)
		var story := Q.story(state,Q.GRAIN)
		check(story.reward_pending and Q.current_event(state,Q.GRAIN).lines[story.line].begins_with("找零呀") and not Q.completed(state,Q.GRAIN),"last line then receipt")
		if not story.reward_pending: quit(1); return
		check(map.reward_dialog.visible and not map.reward_dialog.close_button.visible and map.reward_dialog.accept_button.get_node("AcceptCaption").text=="确认","only confirm on receipt")
		check(map.reward_dialog.card.quantity_label.text=="+2","receipt previews two flowers")
		if index==0: await take_picture("receipt")
		var gift: Dictionary = Q.data.quests[Q.GRAIN].item_reward
		var pending := state.snapshot()
		var wrong := pending.duplicate(true)
		wrong.granted_rewards = wrong.get("granted_rewards", {})
		wrong.granted_rewards[gift.id] = {"item_id":"base.material.zhixuecao" if index == 0 else gift.item_id, "quantity":1}
		check(state.restore(wrong) == "", "conflicting old flower receipt loads")
		var snapshot := state.snapshot()
		var stamp := FileAccess.get_sha256(path)
		map._accept_reward()
		check("记录不符" in map.reward_dialog.error_label.text and map.reward_dialog.visible and state.snapshot() == snapshot and stamp == FileAccess.get_sha256(path), "reject conflicting receipt before completing trade")
		check(map.can_pause_story(), "flower conflict allows restoring a backup")
		map._open_system_menu()
		check(map.is_system_menu_open() and not map.reward_dialog.can_process(), "pause only the conflicting reward")
		if map.is_system_menu_open(): map.system_menu_controller.close()
		check(map.reward_dialog.visible and state.snapshot() == snapshot and stamp == FileAccess.get_sha256(path), "no implicit flower acceptance")
		check(state.restore(pending) == "" and not map.can_pause_story(), "resume valid mandatory flower claim")
		for plant: String in ["kuaiye","zhixuecao"]:
			check(state.add_reward({"id":"base.map_reward.test."+plant,"item_id":"base.material."+plant,"quantity":1})=="","seed ordinary bag item")
		state.set_bag_capacity(state.storage_used_slots()-index)
		check(state.storage_used_slots()>=state.storage_capacity_limit() and state.storage_over_capacity()==(index==1) and herb.item_id not in state.snapshot().owned_units.values(),"full or overloaded bag without this kind of flower")
		var before := state.snapshot()
		var xp_before := int(state.growth.experience)
		check(map.reward_dialog.change_cards.size()==1 and map.reward_dialog.change_cards[0].entry.quantity==10,"experience shares the completion receipt")
		check(not isolated_command(Q.GRAIN,"accept","",directory+"missing/file.json").is_empty() and state.snapshot()==before,"save failure keeps reward pending")
		map._accept_reward()
		check(state.growth.experience==xp_before+10,"experience commits with the original reward")
		var flower: String = herb.item_id
		check(state.snapshot().owned_units.values().count(flower)==before.owned_units.values().count(flower)+2 and state.spirit_stones==before.spirit_stones,"exactly two flowers and no coins")
		check(Q.completed(state,Q.GRAIN) and Q.GRAIN not in state.quest_tracking.ids and Q.marker_points(state,AREA).is_empty(),"completion clears tracking")
		var received := state.snapshot()
		check(isolated_command(Q.GRAIN,"accept")=="" and received==state.snapshot(),"no second receipt")
		check(WorldCalendar.advance(state.calendar,10,"test")=="" and Q.interaction(state,AREA,YARD,true).is_empty(),"days alone never unlock revisit")
		check(state.restore(received)=="" and Q.interaction(state,AREA,YARD,true).is_empty(),"same-map reload is not a return")
		var town := index==0
		var gate := AREA+(".point.n01" if town else ".point.n10")
		state.set_map_location(AREA,gate)
		state.set_map_location(AREA,YARD)
		check(Q.interaction(state,AREA,YARD,true).is_empty(),"walking inside region does not count")
		var outside := RiverQuest.TOWN if town else "base.map.quyu.baishacun"
		check(state.set_map_location(outside,outside+(".point.n30" if town else ".point.n01")),"leave Qingheyuan")
		check(Q.interaction(state,AREA,YARD,true).is_empty(),"leaving alone does not unlock the conversation")
		check(state.set_map_location(AREA,gate) and Q.scene_ready(state,Q.GRAIN,"revisit"),"next entry from either gate unlocks immediately")
		check(state.restore(JSON.parse_string(JSON.stringify(state.snapshot())))=="" and Q.scene_ready(state,Q.GRAIN,"revisit"),"return persists")
		arrive(11)
		check(not map.event_state.is_active() and Q.marker_points(state,AREA).is_empty(),"no automatic interruption at yard")
	var grants := state.granted_rewards.duplicate(true)
	check(map._try_start_event(YARD,"click",true) and Q.story(state,Q.GRAIN).active=="revisit","optional conversation after returning")
	finish_side(Q.GRAIN)
	check(Q.interaction(state,AREA,YARD,true).is_empty() and grants==state.granted_rewards,"one epilogue without another reward")
	Meta.stop()
	map.deactivate_location()
	map.free()
	print("Grain for flowers: %d checks, %d failures, %s"%[checks,failures,directory])
	quit(1 if failures else 0)
