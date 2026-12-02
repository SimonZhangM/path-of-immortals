extends "res://tests/river_quest_tests.gd"

const JADE := "base.map_item.warm_jade"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/river-jade-reply-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	render = DisplayServer.get_name()!="headless"
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	await switch_to("qingshihewan",21)
	check(RiverQuest.configuration_error().is_empty(),"story configuration valid")
	var fixture := state.snapshot()
	for id: String in fixture.quests[QuestState.ID].counts: fixture.quests[QuestState.ID].counts[id] = 1
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	var saved: Dictionary = fixture.quests[RiverQuest.ID]
	saved.done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine"]
	saved.accepted_location = RiverQuest.RIVER
	saved.active = "return_jade"
	saved.line = 1
	saved.reward_pending = true
	saved.location = {"map_id":RiverQuest.RIVER,"point_id":RiverQuest.data.scenes.return_jade.point_id}
	fixture.map_location = saved.location.duplicate(true)
	fixture.owned_units["test.jade_reply.1"] = JADE
	fixture.owned_units["test.jade_reply.2"] = JADE
	check(state.restore(fixture).is_empty(),"old pending handover cursor remains valid")
	check(MapLoadoutStore.save(state,path).is_empty(),"isolated fixture saves")
	arrive(20)
	check(map.reward_dialog.visible and RiverQuest.story(state).active=="return_jade","no reply before confirming handover")
	var count_before := RiverQuest.bag_count(state,JADE)
	var before := state.snapshot()
	map.inventory_save_path = directory+"missing/fail.json"
	map.river_story_controller.accept_reward()
	check(state.snapshot()==before and map.reward_dialog.visible,"failed save neither consumes jade nor starts reply")
	map.inventory_save_path = path
	map.river_story_controller.accept_reward()
	check(RiverQuest.bag_count(state,JADE)==count_before-1,"confirm consumes exactly one jade")
	check(RiverQuest.done(state,"return_jade") and RiverQuest.story(state).active=="return_jade_reply","successful handover automatically starts reply")
	check(not map.reward_dialog.visible and map.travel.paused,"reply holds dialogue after closing handover")
	check(map.dialogue.speaker_name.text=="沈砚舟","reply uses Shen portrait and name")
	check(map.dialogue.picture.illustration.texture.resource_path=="res://assets/map-event-2-6.webp","reply retains river medicine illustration")
	check(RiverQuest.command(state,path,"accept").is_empty() and RiverQuest.bag_count(state,JADE)==count_before-1,"duplicate confirm cannot consume another jade")
	await create_timer(0.3).timeout
	await shot("shen-thanks")
	map._advance_dialogue()
	var resume: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(resume,path).is_empty(),"reply reloads from isolated save")
	check(RiverQuest.story(resume).active=="return_jade_reply" and RiverQuest.story(resume).line==1,"reload preserves reply cursor")
	check(RiverQuest.bag_count(resume,JADE)==count_before-1,"reload preserves single handover")
	finish_scene("return_jade_reply")
	check(not map.travel.paused and RiverQuest.story(state).active.is_empty(),"reply completes and releases walking")
	check(RiverQuest.arrival(state,RiverQuest.TOWN,RiverQuest.data.scenes.invite_doctor.point_id)=="invite_doctor","next stage remains inviting doctor")
	var legacy := state.snapshot()
	legacy.quests[RiverQuest.ID].done.erase("return_jade_reply")
	check(state.restore(legacy).is_empty(),"already returned old save remains valid")
	check(RiverQuest.arrival(state,RiverQuest.RIVER,RiverQuest.data.scenes.return_jade.point_id).is_empty(),"old completed return does not replay reply or handover")
	resume = null
	map.deactivate_location()
	map.free()
	state = null
	await settle()
	print("River jade reply: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
