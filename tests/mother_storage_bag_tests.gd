extends "res://tests/qinglan_departure_tests.gd"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/mother-storage-bag-20261130/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	await switch_to("baishacun",5)
	if not map.startup_error.is_empty(): quit(1); return
	check(Departure.configuration_error().is_empty(),"lesson and tiny notice configuration valid")
	check(state.storage_capacity_limit()==40,"initial bag capacity is 40")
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
	fixture.bag_capacity = 50; fixture.bag_capacity_version = 1
	check(state.restore(fixture).is_empty() and state.storage_capacity_limit()==40,"old default 50 becomes 40 before receiving bag")
	var old_default := fixture.duplicate(true)
	old_default.bag_capacity = 100; old_default.erase("bag_capacity_version")
	check(state.restore(old_default).is_empty() and state.storage_capacity_limit()==40,"unversioned old default 100 becomes 40")
	old_default.bag_capacity_version = 1
	check(state.restore(old_default).is_empty() and state.storage_capacity_limit()==100,"explicit earlier expansion to 100 survives")
	check(state.restore(fixture).is_empty(),"restore pre-lesson fixture")
	map.qinglan_departure_controller.begin("mother")
	var lesson := int(Departure.data.scenes.mother.storage_upgrade.after_line)
	var steps := 0
	while Departure.story(state).line<lesson and steps<40:
		if Departure.story(state).reward_pending: map._accept_reward()
		else: map._advance_dialogue()
		steps += 1
	check(steps<40 and Departure.story(state).line==lesson,"reach learned-to-use line after existing coin receipt")
	check(state.spirit_stones==237 and state.storage_capacity_limit()==40,"200 coins remain separate from bag upgrade")
	var before_lesson := state.snapshot()
	check(not Departure.command(state,directory+"missing/fail.json","advance").is_empty() and state.snapshot()==before_lesson,"failed lesson save neither upgrades nor advances")
	map._advance_dialogue()
	var controller = map.qinglan_departure_controller
	check(Departure.story(state).line==lesson+1 and state.storage_capacity_limit()==100,"capacity becomes 100 at lesson completion")
	check(state.snapshot().owned_units==before_lesson.owned_units and state.spirit_stones==237,"bag upgrade preserves inventory and coins")
	check(controller.storage_notice.visible and map.travel.paused and map.event_state.phase=="dialogue_paused","tiny notice pauses the farewell")
	var art: AtlasTexture = controller.storage_notice.backing.texture
	check(art.atlas.resource_path=="res://assets/UI-jiaohu-size-tiny.png","uses requested tiny artwork")
	check(controller.storage_notice.message.text=="已换上储物袋，\n当前储物上限为100。" and not controller.storage_notice.cancel_button.visible,"notice text and single confirmation")
	check(map.dialogue.visible,"preceding dialogue and story picture remain under notice")
	await settle()
	if render: await create_timer(0.8).timeout
	await shot("mother-storage-bag-tiny")
	await switch_to("baishacun",5)
	controller = map.qinglan_departure_controller
	check(Departure.story(state).line==lesson+1 and state.storage_capacity_limit()==100 and controller.storage_notice.visible,"pending notice survives disk reload with upgraded capacity")
	map.inventory_save_path = directory+"missing/fail.json"
	controller.storage_notice.confirm_button.pressed.emit()
	check(controller.storage_notice.visible and Departure.story(state).line==lesson+1 and not controller.storage_notice.error_label.text.is_empty(),"failed confirmation stays on notice")
	map.inventory_save_path = path
	var echo := InputEventKey.new()
	echo.keycode=KEY_SPACE; echo.pressed=true; echo.echo=true
	controller.handle_choice_input(echo)
	check(Departure.story(state).line==lesson+1,"held space cannot dismiss notice")
	var press := InputEventKey.new()
	press.keycode=KEY_SPACE; press.pressed=true
	check(controller.handle_choice_input(press),"space confirmation handled")
	check(not controller.storage_notice.visible and Departure.story(state).line==lesson+2 and state.storage_capacity_limit()==100,"confirmation resumes mother's final reminder")
	finish_departure()
	check(Departure.story(state).done==["mother"] and state.storage_capacity_limit()==100 and state.spirit_stones==237,"farewell ends normally without additional coins")
	var completed := state.snapshot()
	completed.bag_capacity = 50; completed.bag_capacity_version=1
	completed.quests[Departure.ID].dialogue_revision=2
	completed.granted_rewards.erase(Departure.data.scenes.mother.reward.id)
	completed.spirit_stones=56
	check(state.restore(completed).is_empty() and state.storage_capacity_limit()==100 and state.spirit_stones==56,"old completed farewell upgrades capacity without retroactive coins")
	check(Departure.story(state).active.is_empty() and Departure.arrival(state,Departure.data.locations.mother.map_id,Departure.data.locations.mother.point_id).is_empty(),"old completed farewell does not replay")
	completed.bag_capacity=150
	check(state.restore(completed).is_empty() and state.storage_capacity_limit()==150,"larger explicit bag remains intact")
	check(int(state.snapshot().bag_capacity_version)==MapLoadoutState.BAG_CAPACITY_VERSION,"capacity migration version persisted")
	var larger := Departure.event("mother",state)
	check("150" in larger.notices[str(lesson+1)].text and "150" in larger.lines[lesson+1],"the lesson reports the existing larger bag")
	var old := Departure.initial()
	old.active="mother"; old.location=Departure.data.locations.mother.duplicate(true)
	old.accepted_location=Departure.data.accepted_location; old.dialogue_revision=2
	for line in [19,20,21,22,23]:
		old.line=line
		check(Departure.valid(old) and Departure.normalized(old).line==mini(line,21)+6,"old gift-era cursor resumes new lesson: "+str(line))
	old.line=24
	check(not Departure.valid(old),"old out-of-range cursor rejected")
	# Read-only copy of the user's current 05 slot; actual source is never loaded by Godot.
	var copy_path := OS.get_environment("MOTHER_BAG_SAVE05_COPY")
	if not copy_path.is_empty():
		var raw: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(copy_path))
		var before_hash := FileAccess.get_sha256(copy_path)
		check("mother" in raw.quests[Departure.ID].done,"current slot 05 already completed mother's farewell")
		check(state.restore(raw).is_empty() and state.storage_capacity_limit()>=100,"current slot 05 copy adopts upgraded capacity")
		check(state.spirit_stones==int(raw.spirit_stones) and state.snapshot().owned_units==raw.owned_units and state.map_location==raw.map_location,"current slot 05 preserves currency belongings and position")
		check(FileAccess.get_sha256(copy_path)==before_hash,"source copy remains read only")
	map.deactivate_location(); map.free(); state=null
	await settle()
	print("MOTHER STORAGE BAG: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
