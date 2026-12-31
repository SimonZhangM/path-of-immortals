extends "res://tests/qinglan_departure_tests.gd"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/qinglan-mother-gift-20261129/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	await switch_to("baishacun",5)
	if not map.startup_error.is_empty(): quit(1); return
	check(Departure.configuration_error().is_empty(),"gift configuration valid")
	var fixture := state.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	fixture.quests[HomecomingQuest.ID].accepted_location = HomecomingQuest.data.shop.map_id
	fixture.quests[HomecomingQuest.ID].letter_received = true
	fixture.quests[HomecomingQuest.ID].home_reunited = true
	fixture.quests[HomecomingQuest.ID].guidance_completed = true
	fixture.narrative.flags[HomecomingQuest.FIRST_QI_FLAG] = true
	fixture.narrative.flags[HomecomingQuest.PREPARATION_FLAG] = true
	fixture.narrative.flags[HomecomingQuest.COMPLETED_FLAG] = true
	fixture.quests[Departure.ID] = Departure.initial()
	fixture.spirit_stones = 37
	check(state.restore(fixture).is_empty() and Departure.available(state),"completed homecoming fixture")
	map.qinglan_departure_controller.begin("mother")
	check(Departure.story(state).active=="mother","real home controller starts farewell")
	var village: String = HomecomingQuest.data.home.map_id
	var discovery := village+".point.n04"
	check(state.visit_map_point(village,discovery),"pending visit before resuming farewell")
	map.qinglan_departure_controller.begin("mother")
	check(map._saved_loadout_revision!=state.revision,"resuming a farewell is not a save")
	check(map._save_loadout().is_empty() and discovery in Files.read(path).map_visited.get(village,[]),"normal save persists the pending visit")
	var entry: Dictionary = Departure.data.scenes.mother
	while Departure.story(state).line<int(entry.reward_after_line):
		map._advance_dialogue()
	check(state.spirit_stones==37 and not Departure.story(state).reward_pending,"gift is not granted ahead of receipt")
	check(Departure.story(state).line==entry.reward_after_line and entry.line_speakers[entry.reward_after_line]=="base.map_player.chen_yu","receipt follows player's acceptance")
	map._advance_dialogue()
	check(Departure.story(state).reward_pending and map.reward_dialog.visible,"actual receipt shown")
	check(map.event_state.phase=="reward" and map.dialogue.visible and not map.reward_dialog.shade.visible,"receipt retains farewell picture and dialogue")
	check(map.reward_dialog.card.entry.id==MapGatheringRewards.SPIRIT_STONE_ID and int(map.reward_dialog.card.entry.quantity)==200,"receipt shows 200 spirit stones")
	var pending := state.snapshot()
	check(Departure.command(state,path,"advance").is_empty() and state.snapshot()==pending,"pending gift blocks dialogue advance")
	check(not Departure.command(state,directory+"missing/fail.json","accept").is_empty() and state.snapshot()==pending,"failed save grants nothing and keeps receipt")
	var capped := pending.duplicate(true)
	capped.spirit_stones = MapLoadoutState.MAX_INTEGER-199
	check(state.restore(capped).is_empty(),"currency cap fixture")
	var before_cap := state.snapshot()
	check(not Departure.command(state,path,"accept").is_empty() and state.snapshot()==before_cap,"currency overflow is atomic")
	check(state.restore(pending).is_empty(),"restore pending receipt")
	await switch_to("baishacun",5)
	check(Departure.story(state).reward_pending and map.reward_dialog.visible and state.spirit_stones==37,"pending receipt resumes after disk reload")
	map.reward_dialog.accept_button.pressed.emit()
	check(state.spirit_stones==237 and state.has_reward(entry.reward.id),"real accept button grants exactly 200 once")
	check(not map.reward_dialog.visible and not Departure.story(state).reward_pending and Departure.story(state).line==entry.reward_after_line+1,"receipt continues mother's reassurance")
	var received := state.snapshot()
	check(Departure.command(state,path,"accept").is_empty() and state.snapshot()==received,"duplicate acceptance grants nothing")
	await switch_to("baishacun",5)
	check(state.spirit_stones==237 and Departure.story(state).line==entry.reward_after_line+1 and (map.reward_dialog==null or not map.reward_dialog.visible),"received gift and dialogue cursor survive disk reload")
	finish_departure()
	check(Departure.story(state).done==["mother"] and not map.travel.paused and state.spirit_stones==237,"farewell finishes only after remaining dialogue")
	check(Departure.arrival(state,Departure.data.locations.mother.map_id,Departure.data.locations.mother.point_id).is_empty(),"finished farewell does not replay")
	var old := Departure.initial()
	old.active = "mother"
	old.accepted_location = Departure.data.accepted_location
	old.location = Departure.data.locations.mother.duplicate(true)
	old.dialogue_revision = 1
	for index in [0,14,15,16,17]:
		old.line = index
		check(Departure.valid(old),"legacy mother cursor accepted: "+str(index))
		var migrated := Departure.normalized(old)
		check(migrated.line==mini(index,15)+(6 if index>10 else 0) and Departure.normalized(migrated)==migrated,"legacy mother cursor inserts gift once: "+str(index))
	old.line = 18
	check(not Departure.valid(old),"invalid legacy mother cursor rejected")
	old.active = ""; old.line = 0; old.location = {}; old.done = ["mother"]
	var legacy := received.duplicate(true)
	legacy.quests[Departure.ID] = old
	legacy.granted_rewards.erase(entry.reward.id)
	legacy.spirit_stones = 37
	check(state.restore(legacy).is_empty(),"completed legacy farewell restores without gift receipt")
	check(Departure.command(state,path,"advance").is_empty() and Departure.command(state,path,"accept").is_empty() and state.spirit_stones==37,"completed legacy farewell has no retroactive payment")
	# The new revision must not reapply the older spirit-root dialogue migration.
	var roots := Departure.initial()
	roots.active = "root_test_3"; roots.line = 5; roots.dialogue_revision = 1
	roots.accepted_location = Departure.data.accepted_location
	roots.location = Departure.data.locations.root_test.duplicate(true)
	roots.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion"]
	roots.token_received = true
	check(Departure.valid(roots) and Departure.normalized(roots).line==5,"revision one root-test position stays unchanged")
	roots.erase("dialogue_revision")
	var mapping: Array = Departure.data.scenes.root_test_3.legacy_line_map
	for index in mapping.size():
		roots.line = index
		check(Departure.valid(roots) and Departure.normalized(roots).line==int(mapping[index]),"revision zero root-test migration preserved")
	map.deactivate_location(); map.free(); state=null
	await settle()
	print("QINGLAN MOTHER GIFT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
