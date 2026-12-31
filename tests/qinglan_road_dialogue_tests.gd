extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "user://qinglan-road/run-%d"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session.json"
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var map := await boot("diecuifeng","base.map.quyu.diecuifeng.point.n03")
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(Departure.configuration_error().is_empty(),"road dialogue configuration valid")
	var fixture: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","outpost"]
	saved.token_received = true
	fixture.quests[Departure.ID] = saved
	check(map.loadout.restore(fixture).is_empty(),"incomplete farewells fixture")
	for key: String in Departure.ROAD_SCENES:
		var loc: Dictionary = Departure.data.locations[key]
		check(Departure.arrival(map.loadout,loc.map_id,loc.point_id).is_empty(),"all farewells required for "+key)
	saved.done.append_array(["clinic","town_guard"])
	saved.dialogue_revision = 9
	check(map.loadout.restore(fixture).is_empty(),"legacy road-stage save with no new flags loads")
	var old_fixture: Dictionary = map.loadout.snapshot()
	check(Departure.data.locations.road_departure.point_id=="base.map.quyu.diecuifeng.point.n03","image 1 node")
	check(Departure.data.locations.road_signpost.point_id=="base.map.quyu.qinglanshandao.point.n02","image 2 node")
	check(Departure.data.locations.road_approach.point_id=="base.map.quyu.qinglanshandao.point.n20","image 3 node")
	for key: String in Departure.ROAD_SCENES:
		var loc: Dictionary = Departure.data.locations[key]
		var slug: String = loc.map_id.trim_prefix("base.map.quyu.")
		if map.definition.id!=loc.map_id:
			map.queue_free()
			await settle()
			map = await boot(slug,loc.point_id)
			map.activate_location()
		place(map,loc.map_id+".point.n01")
		check(not Departure.command(map.loadout,save_path,"begin",key).is_empty(),"wrong node cannot begin "+key)
		place(map,loc.point_id)
		var before: Dictionary = map.loadout.snapshot()
		check(not Departure.command(map.loadout,output+"/missing/fail.json","begin",key).is_empty() and map.loadout.snapshot()==before,"failed begin preserves state "+key)
		map._on_node_arrived(loc.point_id)
		check(Departure.story(map.loadout).active==key and map.event_state.is_active(),"actual arrival starts "+key)
		check(map.travel.paused and Departure.story(map.loadout).line==0,"travel pauses on observation "+key)
		var event := Departure.event(key,map.loadout)
		check(event.lines.size()==2 and event.line_speakers==["base.map_player.chen_yu","base.map_player.chen_yu"],"both lines belong to player "+key)
		await settle()
		check(map.dialogue.text_label.get_parsed_text()==event.lines[0],"full first line rendered "+key)
		await capture(key)
		map._advance_dialogue()
		check(Departure.story(map.loadout).line==1,"advance persists second line "+key)
		map.queue_free()
		await settle()
		map = await boot(slug,loc.point_id)
		map.activate_location()
		await settle()
		check(Departure.story(map.loadout).active==key and Departure.story(map.loadout).line==1 and map.event_state.is_active(),"reload resumes exact line "+key)
		check(map.dialogue.text_label.get_parsed_text()==event.lines[1],"second line displayed after reload "+key)
		before = map.loadout.snapshot()
		check(not Departure.command(map.loadout,output+"/missing/fail.json","advance").is_empty() and map.loadout.snapshot()==before,"failed completion preserves state "+key)
		map._advance_dialogue()
		check(Departure.story(map.loadout).done.count(key)==1 and Departure.story(map.loadout).active.is_empty(),"completed once "+key)
		check(not map.travel.paused and not map.event_state.is_active(),"travel resumes "+key)
		check(Departure.arrival(map.loadout,loc.map_id,loc.point_id).is_empty() and not map.qinglan_departure_controller.try_arrival(loc.point_id,true),"revisit/click does not replay "+key)
	check(Departure.display_entry(map.loadout,{}).stage_id=="road","road observations do not grant gate permission")
	place(map,"base.map.quyu.qinglanshandao.point.n22")
	map._on_node_arrived(map.travel.current_node_id)
	check(Departure.story(map.loadout).active=="gate" and not map.is_exit_open(),"N22 still starts 4-6 before transfer")
	while Departure.story(map.loadout).active=="gate": map._advance_dialogue()
	check(map.is_exit_open() and not map.exit_dialog.confirm_button.disabled,"4-6 completion allows existing transfer")
	map._cancel_exit()
	for key: String in Departure.ROAD_SCENES:
		var loc: Dictionary = Departure.data.locations[key]
		check(Departure.arrival(map.loadout,loc.map_id,loc.point_id).is_empty(),"no backward replay after gate "+key)
	# Old saves already beyond the road remain valid and need no backtracking.
	old_fixture.quests[Departure.ID].done.append_array(["mountain_gate","gate"])
	check(map.loadout.restore(old_fixture).is_empty(),"legacy gate-complete save without road observations still loads")
	for key: String in Departure.ROAD_SCENES:
		var loc: Dictionary = Departure.data.locations[key]
		check(Departure.arrival(map.loadout,loc.map_id,loc.point_id).is_empty(),"legacy completed save suppresses "+key)
	var invalid: Dictionary = Departure.story(map.loadout).duplicate(true)
	invalid.done.erase("gate")
	invalid.done.erase("mountain_gate")
	invalid.done.erase("clinic")
	invalid.done.append("road_departure")
	check(not Departure.valid(invalid),"reject road completion lacking farewell prerequisite")
	var result := {"checks":checks,"failures":failures,"output":output}
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("QINGLAN_ROAD "+JSON.stringify(result))
	map.queue_free()
	quit(1 if failures else 0)
