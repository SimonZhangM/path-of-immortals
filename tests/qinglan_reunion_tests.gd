extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-reunion-route-20261120"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session-%d.json"%Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var map := await boot("qinglanzong",SECT+".point.n01")
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(Departure.configuration_error().is_empty(),"route story configuration valid")
	check(not Departure.data.locations.has("reunion") and map.travel.adjacency[SECT+".point.n01"].any(func(edge): return edge.to == SECT+".point.n30"),"reunion stays on the direct entry route")
	var fixture: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate"]
	saved.token_received = true
	fixture.quests[Departure.ID] = saved
	check(map.loadout.restore(fixture).is_empty(),"old gate-complete fixture remains valid")
	for point: String in map.travel.node_positions:
		check(Departure.arrival(map.loadout,SECT,point).is_empty(),"no ordinary node triggers reunion "+point)
	check(Departure.marker_points(map.loadout,SECT).is_empty(),"no invented NPC node sign")
	check(QuestTracking.targets(Departure.display_entry(map.loadout,{}))[0].point_id==SECT+".point.n30","objective directs player along entry route toward root stone")
	check(not Departure.command(map.loadout,save_path,"begin","reunion").is_empty(),"node begin cannot bypass travel trigger")
	map.travel.exploration_enabled = false
	var trigger: Dictionary = Departure.data.route_triggers.reunion
	var route: MapRoute = map.content.get_node("Routes/R01_N01_N30")
	var expected := route.curve.sample_baked(route.curve.get_baked_length()*float(trigger.progress))
	check(is_equal_approx(float(trigger.progress),0.5),"blue point projected to actual baked curve")
	var premature := fixture.duplicate(true)
	premature.quests[Departure.ID].done.erase("gate")
	check(map.loadout.restore(premature).is_empty(),"pre-gate fixture")
	check(not Departure.route_available(map.loadout,SECT),"gate permission required")
	check(map.travel.request_destination(SECT+".point.n03"),"can exercise unqualified traversal")
	map.travel.advance(100)
	check(Departure.story(map.loadout).active.is_empty() and map.travel.current_node_id==SECT+".point.n03","unqualified walk does not interrupt")
	check(map.loadout.restore(fixture).is_empty(),"restore qualified fixture")
	place(map,SECT+".point.n01")
	map.travel.exploration_enabled = false
	var actual_path: String = map.inventory_save_path
	map.inventory_save_path = output+"/missing/fail.json"
	var before: Dictionary = map.loadout.snapshot()
	check(map.travel.request_destination(SECT+".point.n31"),"request multi-edge destination")
	map.travel.advance(100)
	check(map.travel.paused and map.travel.map_position.distance_to(expected)<0.1,"large movement step stops exactly on blue point")
	check(map.travel.current_node_id==SECT+".point.n01" and map.travel.mode!="idle","checkpoint is mid-edge, not node arrival")
	check(map.loadout.snapshot()==before and Departure.story(map.loadout).active.is_empty(),"failed begin save does not publish story state")
	check(map.qinglan_departure_controller.retry_begin=="reunion","failed begin is retryable in dialogue")
	map.inventory_save_path = actual_path
	map._advance_dialogue()
	check(Departure.story(map.loadout).active=="reunion" and map.event_state.is_active(),"retry persists and opens reunion")
	check(map.dialogue.speaker_name.text=="沈砚舟" and map.dialogue.portrait.texture.atlas.resource_path=="res://assets/ui-portrait-npc-shenyanzhou.webp","existing Shen dialogue and portrait reused")
	await capture("reunion-blue-point")
	for i in 4: map._advance_dialogue()
	check(Departure.story(map.loadout).line==4,"each line advances persistently")
	await settle()
	check(not map.dialogue.text_label.get_parsed_text().contains("{player.cultivation}"),"actual cultivation placeholder resolved")
	var damaged: Dictionary = Departure.story(map.loadout).duplicate(true)
	damaged.route_resume.progress = -0.1
	check(not Departure.valid(damaged),"invalid saved arc length rejected")
	map.deactivate_location()
	map.queue_free()
	await settle()
	map = await boot("qinglanzong")
	map.activate_location()
	await settle()
	check(Departure.story(map.loadout).line==4 and map.event_state.is_active(),"reload resumes exact dialogue line")
	check(map.travel.map_position.distance_to(expected)<0.1 and map.travel.paused,"reload restores exact mid-route position")
	check(map.travel.destination_id==SECT+".point.n31","reload retains original destination")
	await capture("reunion-resumed")
	while Departure.story(map.loadout).line<Departure.data.scenes.reunion.lines.size()-1: map._advance_dialogue()
	var ending: Dictionary = map.loadout.snapshot()
	check(not Departure.command(map.loadout,output+"/missing/fail.json","advance").is_empty() and map.loadout.snapshot()==ending,"failed last save retains dialogue and completion state")
	map._advance_dialogue()
	check(Departure.story(map.loadout).done.count("reunion")==1 and map.loadout.narrative.flags.get("base.story.qinglanchujie.reunion_done",false),"one-time completion flag")
	check(not map.travel.paused and not map.event_state.is_active(),"dialogue finish resumes movement")
	check(Departure.display_entry(map.loadout,{}).stage_id=="reunion_done" and QuestTracking.targets(Departure.display_entry(map.loadout,{}))[0].point_id==SECT+".point.n30","root test target appears after reunion")
	for step in 3:
		map.travel.advance(100)
		if Departure.story(map.loadout).active.begins_with("root_test"):
			for i in 40:
				if Departure.story(map.loadout).active.is_empty(): break
				map._advance_dialogue()
	check(map.travel.current_node_id==SECT+".point.n31","continues through the root stone to the permitted trial destination")
	check(Departure.story(map.loadout).route_resume.is_empty(),"finished story clears active route recovery")
	# Leave the trial without starting it.
	for i in 40:
		if Departure.story(map.loadout).active!="trial_intro": break
		map._advance_dialogue()
	map.travel.exploration_enabled = false
	check(map.travel.request_destination(SECT+".point.n01"),"completed story can return through entry path")
	map.travel.advance(100)
	check(map.travel.current_node_id==SECT+".point.n01" and Departure.story(map.loadout).active.is_empty(),"completed reunion does not repeat")
	if map.is_exit_open(): map._cancel_exit()
	check(map.loadout.restore(fixture).is_empty(),"reset isolated fixture for reverse crossing")
	place(map,SECT+".point.n30")
	map.travel.exploration_enabled = false
	check(map.travel.request_destination(SECT+".point.n01"),"reverse journey requested")
	for i in 1000:
		map.travel.advance(0.05)
		if map.travel.paused: break
	check(map.travel.paused and map.travel.map_position.distance_to(expected)<0.1,"fine-step reverse crossing stops at same blue point")
	check(Departure.story(map.loadout).route_resume.from==SECT+".point.n30","reverse direction persisted")
	# A legacy reverse crossing must not publish a new position if migration fails.
	var legacy: Dictionary = map.loadout.snapshot()
	var chapter: Dictionary = legacy.quests[Departure.ID]
	chapter.dialogue_revision = 4
	chapter.location.point_id = SECT+".point.n03"
	legacy.map_location = chapter.location.duplicate()
	chapter.route_resume.from = chapter.location.point_id
	chapter.route_resume.progress = Departure.data.legacy_route_triggers.reunion.progress
	chapter.route_resume.destination = SECT+".point.n07"
	chapter.route_resume.pending_destination = SECT+".point.n04"
	var old_file := FileAccess.open(save_path,FileAccess.WRITE)
	old_file.store_string(JSON.stringify(legacy))
	old_file.close()
	var old_hash := FileAccess.get_sha256(save_path)
	check(map.loadout.restore(legacy).is_empty(),"load old reverse route before repair")
	var untouched: Dictionary = map.loadout.snapshot()
	map.arrival_point_id = ""
	map.inventory_save_path = output+"/missing/repair.json"
	map._restore_saved_location()
	check(not map.startup_error.is_empty() and map.loadout.snapshot()==untouched and FileAccess.get_sha256(save_path)==old_hash,"failed migration stops startup without publishing the new point")
	map.deactivate_location()
	map.queue_free()
	await settle()
	map = await boot("qinglanzong")
	map.activate_location()
	await settle()
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	var repaired: Dictionary = disk.quests[Departure.ID]
	check(map.startup_error.is_empty() and map.qinglan_departure_controller.route_restored and map.travel.paused,"reopening with working storage recovers the route")
	check(disk.map_location==repaired.location and repaired.location.point_id==SECT+".point.n30" and repaired.route_resume.from==repaired.location.point_id,"migration synchronizes all three origins")
	check(repaired.route_resume.destination==SECT+".point.n01" and repaired.route_resume.pending_destination.is_empty(),"recovery clips inaccessible targets")
	var result := {"checks":checks,"failures":failures,"output":output,"trigger_position":[expected.x,expected.y]}
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("QINGLAN_REUNION_ROUTE "+JSON.stringify(result))
	map.deactivate_location()
	map.queue_free()
	quit(1 if failures else 0)
