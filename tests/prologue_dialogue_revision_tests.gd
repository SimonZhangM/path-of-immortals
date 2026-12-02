extends "res://tests/river_quest_tests.gd"
## Approved text changes plus ordering, legacy cursors and transfer boundaries.
const Q = preload("res://scripts/quests/mountain_side_quests.gd")
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")

func main_two_complete() -> Dictionary:
	var raw := state.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: raw.quests[QuestState.ID].counts[goal.id] = goal.required
	raw.quests[QuestState.ID].story = QuestStory.migrated({"counts":raw.quests[QuestState.ID].counts})
	raw.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	raw.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	return raw

func check_root_migration(base: Dictionary) -> void:
	var root_sets := {"1":["thunder"],"2":["water","thunder"],"3":["metal","wood","water"],"4":["wood","fire","wind","thunder"],"5":["metal","wood","water","wind","thunder"],"other":["metal","wood","water","fire","earth","wind","thunder"]}
	for suffix: String in root_sets:
		var scene := "root_test_"+suffix
		var saved := Departure.initial()
		saved.accepted_location = Departure.data.accepted_location
		saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion"]
		saved.token_received = true
		saved.active = scene
		saved.location = Departure.data.locations.root_test.duplicate(true)
		saved.erase("dialogue_revision")
		var mapping: Array = Departure.data.scenes[scene].legacy_line_map
		for old_line in mapping.size():
			saved.line = old_line
			check(Departure.valid(saved),"legacy root cursor accepted: "+scene+"/"+str(old_line))
			var migrated := Departure.normalized(saved)
			var expected: int = int(mapping[old_line])
			if Departure.data.scenes[scene].has("revision_3_line_map"): expected = int(Departure.data.scenes[scene].revision_3_line_map[expected])
			check(migrated.line==expected and Departure.valid(migrated),"legacy root cursor migrates by meaning")
			check(Departure.normalized(migrated)==migrated,"root migration is idempotent")
		saved.line = mapping.size()
		check(not Departure.valid(saved),"out-of-range legacy cursor rejected")
		saved.line = 4.5
		check(not Departure.valid(saved),"fractional legacy cursor rejected before migration")
		saved.line = mapping.size()-1
		var raw := base.duplicate(true)
		raw.quests[Departure.ID] = saved
		raw.map_location = saved.location.duplicate(true)
		raw.growth.roots = root_sets[suffix].duplicate()
		check(state.restore(raw).is_empty(),"full legacy save restores final root line "+suffix)
		check(Departure.story(state).line==Departure.data.scenes[scene].lines.size()-1,"resume last line without replaying the test")
		var ev := Departure.event(scene,state)
		check(ev.illustration.root_display.start_line==4 and ev.illustration.root_display.elements==root_sets[suffix],"reveal timing and real roots unchanged")
		check(not str(ev.lines).contains("{实际属性列表}"),"all root placeholders resolved")
		var teaching: String = {"1":"那我就先专心练这一系？","2":"那我可以两边都学？","5":"五系都有，不等于你非得五系一起练。"}.get(suffix,"有几系灵根，就得几系一起学吗？")
		check(str(ev.lines).contains(teaching),"root teaching matches each branch")
		var before := state.snapshot()
		check(not Departure.command(state,directory+"missing/save.json","advance").is_empty() and state.snapshot()==before,"failed save does not complete migrated dialogue")
		check(MapLoadoutStore.save(state,path).is_empty(),"persist migrated dialogue")
		var reloaded := Files.read(path)
		check(state.restore(reloaded).is_empty() and state.snapshot().quests==before.quests,"disk reload does not migrate twice")
		check(Departure.command(state,path,"advance").is_empty() and "root_test" in Departure.story(state).done,"complete migrated result once")
		check(Departure.arrival(state,Departure.data.locations.trial_intro.map_id,Departure.data.locations.trial_intro.point_id)=="trial_intro","next trial remains available")
		check(state.growth.roots==root_sets[suffix],"migration never changes roots")

func check_homecoming(base: Dictionary) -> void:
	for rescued: bool in [false,true]:
		var raw := base.duplicate(true)
		var merchant := MerchantRoadQuest.initial()
		merchant.accepted_location = RiverQuest.TOWN
		if rescued:
			merchant.stage = "completed"
			merchant.town_talk_done = true
		raw.quests[MerchantRoadQuest.ID] = merchant
		raw.map_location = HomecomingQuest.data.shop.duplicate(true)
		check(state.restore(raw).is_empty(),"letter order fixture")
		var event := HomecomingQuest.event("intro",state)
		check(event.lines[2]==("那我正好回去看看她。" if rescued else "好，我先放进包里。也有些日子没回去看她了。"),"letter wording follows rescue progress")
		check(event.reward_after_line==0 and event.lines.size()==HomecomingQuest.data.scenes.intro.lines.size(),"letter receipt index and cursor range unchanged")
		check(HomecomingQuest.command(state,path,"begin","intro").is_empty(),"both orders can begin homecoming")
		map.homecoming_story_controller.present()
		check(map.homecoming_story_controller._event("intro").lines==event.lines,"live map controller uses selected variant")
		check(HomecomingQuest.command(state,path,"advance").is_empty() and HomecomingQuest.story(state).reward_pending,"letter pauses at original handover")
		var before := state.snapshot()
		check(not HomecomingQuest.command(state,directory+"missing/save.json","accept").is_empty() and state.snapshot()==before,"failed receipt is atomic")
		var item: String = HomecomingQuest.data.scenes.intro.reward.item_id
		var count := RiverQuest.item_count(state,item)
		check(HomecomingQuest.command(state,path,"accept").is_empty() and RiverQuest.item_count(state,item)==count+1,"letter granted once")
		check(state.restore(Files.read(path)).is_empty() and HomecomingQuest.story(state).line==1,"letter branch resumes from disk")
		check(HomecomingQuest.event("intro",state).lines==event.lines,"letter branch stable on reload")
		check(HomecomingQuest.command(state,path,"accept").is_empty() and RiverQuest.item_count(state,item)==count+1,"duplicate receipt does not grant another letter")
		while not HomecomingQuest.story(state).active.is_empty():
			check(HomecomingQuest.command(state,path,"advance").is_empty(),"finish letter line")
		check(HomecomingQuest.accepted(state),"letter main quest independent of merchant rescue")
		map.homecoming_story_controller.finish()

func check_merchant(base: Dictionary) -> void:
	for departed: bool in [false,true]:
		for known: bool in [false,true]:
			var raw := base.duplicate(true)
			var merchant := MerchantRoadQuest.initial()
			merchant.accepted_location = RiverQuest.TOWN
			merchant.stage = "escorting"
			merchant.town_talk_done = true
			raw.quests[MerchantRoadQuest.ID] = merchant
			raw.map_location = MerchantRoadQuest.data.shop.duplicate(true)
			raw.narrative.flags[MerchantRoadQuest.NAME_FLAG] = known
			if departed:
				var departure := Departure.initial()
				departure.accepted_location = Departure.data.accepted_location
				departure.done = ["mother","pharmacy"]
				raw.quests[Departure.ID] = departure
			check(state.restore(raw).is_empty(),"merchant identity fixture")
			var ev := MerchantRoadQuest.event("shop_return",state)
			check(ev.lines[2].contains("先前") == departed,"job description follows pharmacy farewell")
			check(MerchantRoadQuest.command(state,path,"begin","shop_return").is_empty(),"begin shop return")
			check(MerchantRoadQuest.command(state,path,"advance").is_empty(),"advance shop return")
			check(MerchantRoadQuest.story(state).line==(4 if known else 1),"known merchant skips the introduction")
			check(state.restore(Files.read(path)).is_empty() and MerchantRoadQuest.event("shop_return",state).lines==ev.lines,"identity branch resumes unchanged")

func check_marks_and_payment(base: Dictionary) -> void:
	var raw := base.duplicate(true)
	var departure := Departure.initial()
	departure.accepted_location = Departure.data.accepted_location
	departure.done = ["mother","outpost"]
	departure.token_received = true
	raw.quests[Departure.ID] = departure
	raw.map_location = Q.data.quests[Q.MARKS].scenes.intro.location.duplicate(true)
	check(state.restore(raw).is_empty() and not FishingNetQuest.accepted(state),"marks fixture without fishing-net quest")
	check(Q.command(state,path,Q.MARKS,"begin","intro").is_empty() and not Q.story(state,Q.MARKS).unmet,"Xu is an acquaintance independently of fishing quest")
	# A previously persisted alternate cursor must keep its shape and meaning.
	var legacy := state.snapshot()
	legacy.quests[Q.MARKS].unmet = true
	legacy.quests[Q.MARKS].line = 3
	check(state.restore(legacy).is_empty() and Q.current_event(state,Q.MARKS).lines[3].begins_with("许伯"),"legacy alternate intro resumes with corrected relationship")
	var source: Dictionary = Q.data.quests[Q.NAME].scenes.snacks
	for coins: int in [0,1]:
		raw = base.duplicate(true)
		var saved := Q.initial()
		saved.accepted_location = Q.data.quests[Q.NAME].accepted_location
		saved.done = ["intro","help","confront"]
		saved.transfers = ["confront"]
		saved.active = "snacks"
		saved.location = source.location.duplicate(true)
		saved.line = source.transfer.line
		saved.reward_pending = true
		raw.quests[Q.NAME] = saved
		raw.map_location = saved.location.duplicate(true)
		raw.spirit_stones = coins
		check(state.restore(raw).is_empty(),"snack payer fixture")
		check(Q.current_event(state,Q.NAME).lines[saved.line].contains("等摊主包好后"),"point of payment follows wrapping")
		check(Q.command(state,path,Q.NAME,"accept").is_empty() and state.spirit_stones==0,"snack costs one coin or is sponsored")
		var ev := Q.current_event(state,Q.NAME)
		check(str(ev.lines).contains("还分给我呀？")==(coins==0),"sharing dialogue follows payer")
		check(state.restore(Files.read(path)).is_empty() and Q.current_event(state,Q.NAME).lines==ev.lines,"payer and current line survive disk reload")
		var after := state.snapshot()
		check(Q.command(state,path,Q.NAME,"accept").is_empty() and state.snapshot()==after,"repeated payment confirmation cannot charge again")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/dialogue-revision-20261127/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	await switch_to("qingshizhen",10)
	if not map.startup_error.is_empty(): quit(1); return
	check(HomecomingQuest.configuration_error().is_empty() and MerchantRoadQuest.configuration_error().is_empty() and Departure.configuration_error().is_empty() and Q.configuration_error().is_empty(),"updated dialogue configurations valid")
	var base := main_two_complete()
	check_homecoming(base)
	check_merchant(base)
	check_marks_and_payment(base)
	check_root_migration(base)
	Meta.stop()
	map.deactivate_location()
	map.free()
	print("DIALOGUE REVISION: %d checks; %d failures; %s"%[checks,failures,directory])
	quit(1 if failures else 0)
