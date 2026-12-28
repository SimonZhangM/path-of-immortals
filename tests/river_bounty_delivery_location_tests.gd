extends "res://tests/river_bounty_tests.gd"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="res://artifacts/river-bounty-delivery-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	await switch_to("qingshizhen",17)
	var fixture:=town_fixture()
	fixture.quests[MerchantRoadQuest.ID]={"accepted_at":1,"updated_at":1,"accepted_location":RiverQuest.TOWN,"stage":"completed","active":"","line":0,"location":{},"reward_pending":false,"town_talk_done":true}
	fixture.quests[Bounty.ID]=Bounty.initial()
	fixture.quests[Bounty.ID].merge({"accepted_location":Bounty.data.accepted_location,"informed":true},true)
	for unit: String in fixture.owned_units.keys():
		if fixture.owned_units[unit] in ["base.material.shanlang_fang","base.material.cslz_tusk"]: fixture.owned_units.erase(unit)
	check(state.restore(fixture).is_empty() and Bounty.configuration_error().is_empty(),"accepted commission fixture")
	check(state.add_reward({"id":"base.map_reward.test.bounty.location.wolf","item_id":"base.material.shanlang_fang","quantity":3}).is_empty(),"wolf stock")
	check(state.add_reward({"id":"base.map_reward.test.bounty.location.boar","item_id":"base.material.cslz_tusk","quantity":2}).is_empty(),"boar stock")
	check(Bounty.data.mayor==Bounty.board(),"acceptance and delivery share street node")
	check(Bounty.marker_points(state,RiverQuest.TOWN)==[Bounty.board().point_id],"one delivery marker without duplicated shared node")
	check(commission_entry().objectives.back().targets[0].point_id==Bounty.board().point_id and commission_entry().location.name==Bounty.data.accepted_location,"task target and location show street")
	check(Bounty.arrival(state,RiverQuest.TOWN,Bounty.legacy_mayor().point_id).is_empty(),"tree starts no new commission delivery")
	arrive(37)
	check(Bounty.story(state).active=="delivery","street arrival starts handover")
	finish_bounty()
	check(Bounty.story(state).reward_pending,"street handover reaches confirmation")
	var pending:=state.snapshot()
	check(not Bounty.command(state,directory+"missing/fail.json","accept").is_empty() and state.snapshot()==pending,"save failure leaves materials and reward untouched")
	await switch_to("qingshizhen",37)
	check(Bounty.story(state).reward_pending and map.reward_dialog.visible,"street pending handover survives reload")
	var coins:=state.spirit_stones
	var sounds: Array[StringName] = []
	root.get_node("UiButtonAudio").cue_played.connect(func(kind):
		if kind == &"quest_reward": sounds.append(kind))
	root.get_node("GameSettings").apply_values({"ui_particles":false})
	map._accept_reward()
	check(sounds == [&"quest_reward"] and not map.reward_dialog.pick_sound.playing, "one reward cue for saved coins, independent of particles")
	check(Bounty.story(state).completed and state.spirit_stones==coins+18,"eighteen stones paid at street")
	check(Bounty.quantity(state,"base.material.shanlang_fang")==1 and Bounty.quantity(state,"base.material.cslz_tusk")==1,"exact material quantities consumed")
	var complete:=state.snapshot()
	check(Bounty.command(state,path,"accept").is_empty() and state.snapshot()==complete,"duplicate handover cannot pay twice")
	check(Bounty.marker_points(state,RiverQuest.TOWN).is_empty(),"completed delivery marker disappears")
	# Old already-open tree handovers remain loadable and can finish once in place.
	var old:=pending.duplicate(true)
	old.quests[Bounty.ID].location=Bounty.legacy_mayor()
	old.map_location=Bounty.legacy_mayor()
	var restored: MapLoadoutState=MapLoadoutStore.candidate(state).state
	check(restored.restore(old).is_empty(),"legacy tree pending handover loads")
	check(Bounty.marker_points(restored,RiverQuest.TOWN)==[Bounty.legacy_mayor().point_id],"legacy active handover keeps saved target")
	check(Bounty.command(restored,directory+"legacy.json","accept").is_empty() and Bounty.story(restored).completed,"legacy handover can finish without losing materials")
	restored=null
	map.deactivate_location()
	map.free()
	state=null
	await settle()
	print("Bounty delivery location: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
