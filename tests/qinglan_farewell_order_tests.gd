extends "res://tests/qinglan_departure_tests.gd"
const Outings = preload("res://scripts/quests/mountain_side_quests.gd")

func objective_ids() -> Array:
	return QuestTracking.objectives(task_entry()).map(func(row): return row.id)

func play(step: String) -> void:
	var location: Dictionary=Departure.data.locations[step]
	state.map_location=location.duplicate(true)
	var scene:=Departure.arrival(state,location.map_id,location.point_id)
	check(not scene.is_empty(),"scene available: "+step)
	if scene.is_empty(): return
	check(Departure.command(state,path,"begin",scene).is_empty(),"begin "+step)
	var guard:=0
	while not Departure.story(state).active.is_empty() and guard<40:
		check(Departure.command(state,path,"advance").is_empty(),"advance "+step)
		guard+=1
	check(guard<40,"scene ends: "+step)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="user://qinglan-farewell-order-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	Slots.auto_path=directory+"auto.json"; Session.index_path=directory+"session.json"; Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	seed_quest_save(path,"base.map.quyu.qingshizhen",11)
	await switch_to("qingshizhen",11)
	var fixture:=state.snapshot()
	fixture.growth.realm=1
	fixture.growth.layer=1
	fixture.narrative.flags[HomecomingQuest.FIRST_QI_FLAG]=true
	fixture.narrative.flags[HomecomingQuest.COMPLETED_FLAG]=true
	fixture.quests[Departure.ID]=Departure.initial()
	fixture.quests[Departure.ID].accepted_location=Departure.data.accepted_location
	fixture.quests[Departure.ID].done=["mother"]
	fixture.quests[Outings.QINGHE]=Outings.initial()
	fixture.quest_tracking.ids=[Departure.ID]
	for order: Array in [["clinic","pharmacy"],["pharmacy","clinic"]]:
		check(state.restore(fixture).is_empty(),"reset parallel farewell fixture")
		check(not task_entry().people.has(Departure.data.people.outpost),"unknown guide is not shown before introductions")
		check(objective_ids()==["pharmacy","clinic"],"both farewells shown in parallel, Xie hidden")
		check(Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.outpost.point_id).is_empty(),"Xie cannot start before either farewell")
		check(not Outings.available(state,Outings.QINGHE),"outing locked before farewells")
		play(order[0])
		check(objective_ids()==[order[1]],"only remaining farewell tracked")
		check(Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.outpost.point_id).is_empty(),"Xie still blocked after one farewell")
		check(not Outings.available(state,Outings.QINGHE),"clinic alone cannot unlock outing")
		play(order[1])
		check(objective_ids()==["outpost"] and task_entry().stage_id=="outpost","both farewells reveal Xie objective")
		check(not Outings.available(state,Outings.QINGHE),"both farewells alone still cannot unlock outing")
		state.map_location=Departure.data.locations.outpost.duplicate(true)
		var scene:=Departure.arrival(state,RiverQuest.TOWN,state.map_location.point_id)
		check(Departure.command(state,path,"begin",scene).is_empty(),"begin final Xie conversation")
		check(not Outings.available(state,Outings.QINGHE),"starting Xie conversation is insufficient")
		while Departure.story(state).line<Departure.data.scenes[scene].lines.size()-1:
			check(Departure.command(state,path,"advance").is_empty(),"advance Xie to last line")
		check(not Outings.available(state,Outings.QINGHE),"last Xie line must finish first")
		check(Departure.command(state,path,"advance").is_empty(),"finish Xie")
		check(Departure.farewells_done(Departure.story(state)) and not Outings.available(state,Outings.QINGHE),"all three farewells precede the outing")
		check(not Outings.scene_ready(state,Outings.QINGHE,"invite"),"no invitation before settling in")
		check(Departure.story(state).token_received and task_entry().stage_id=="road","main route progresses normally")
		var loaded: MapLoadoutState=MapLoadoutStore.candidate(state).state
		check(MapLoadoutStore.load_into(loaded,path).is_empty() and not Outings.available(loaded,Outings.QINGHE),"reload preserves the return gate")
	var with_token:=fixture.duplicate(true)
	with_token.quests[Departure.ID].done.append("outpost")
	with_token.quests[Departure.ID].token_received=true
	check(state.restore(with_token).is_empty(),"early token save restores")
	var rows: Array=task_entry().objectives
	check(rows.size()==4 and rows[3].id=="outpost" and rows[3].completed and task_entry().people.has(Departure.data.people.outpost),"old token shows receipt and known guide alongside incomplete farewells")
	# Existing early outpost cursors stay readable, without authorizing new ones.
	var old:=fixture.duplicate(true)
	old.quests[Departure.ID].merge({"active":"outpost_new","line":1,"location":Departure.data.locations.outpost.duplicate(true)},true)
	check(state.restore(old).is_empty() and Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.outpost.point_id)=="outpost_new","legacy active outpost dialogue resumes")
	map.deactivate_location(); map.free(); state=null
	await settle()
	print("QINGLAN FAREWELL ORDER: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
