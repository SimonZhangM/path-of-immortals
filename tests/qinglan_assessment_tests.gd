extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-assessment-20261122"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session-%d.json"%Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var map := await boot("qinglanzong",SECT+".point.n30")
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(Departure.configuration_error().is_empty(),"configuration valid")
	check(map.travel.node_positions.size()==31 and map.content.get_node("Routes").get_child_count()==33,"assessment nodes, rest branch and existing residence node")
	for route: MapRoute in map.content.get_node("Routes").get_children():
		check(route.curve.get_point_position(0).is_equal_approx(route.get_node(route.start_point).position) and route.curve.get_point_position(route.curve.point_count-1).is_equal_approx(route.get_node(route.end_point).position),"attached "+route.route_id)
	var fixture: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion"]
	saved.token_received = true
	fixture.quests[Departure.ID] = saved
	var sets := [["thunder"],["water","thunder"],["metal","wind","fire"],["wood","fire","wind","thunder"],["metal","wood","water","wind","thunder"],["metal","wood","water","fire","earth","wind","thunder"]]
	for roots: Array in sets:
		fixture.growth.roots = roots.duplicate()
		check(map.loadout.restore(fixture).is_empty(),"restore root count "+str(roots.size()))
		place(map,SECT+".point.n30")
		check(Departure.arrival(map.loadout,SECT,SECT+".point.n31").is_empty(),"trial locked before test")
		var scene := Departure.arrival(map.loadout,SECT,SECT+".point.n30")
		check(scene=="root_test_"+(str(roots.size()) if roots.size()<=5 else "other"),"correct result branch")
		map.qinglan_departure_controller.begin(scene)
		check(not map.dialogue.root_display.visible,"result hidden before hand touches stone")
		for i in 4: map._advance_dialogue()
		check(map.dialogue.root_display.visible,"result revealed after test action")
		var event := Departure.event(scene,map.loadout)
		check(event.illustration.root_display.elements.size()==roots.size(),"actual attributes used")
		check(not str(event.lines).contains("{实际属性列表}"),"actual attributes substituted")
		var expected_class := {1:"天灵根",2:"双灵根",3:"真灵根",4:"伪灵根",5:"伪灵根"}
		if expected_class.has(roots.size()): check(str(event.lines).contains(expected_class[roots.size()]),"correct root classification")
		else: check(not str(event.lines).contains("伪灵根"),"test seven roots not misreported")
		var raw: Dictionary = map.loadout.snapshot()
		check(map.loadout.restore(raw).is_empty(),"result dialogue snapshot restores")
		map.qinglan_departure_controller.present()
		check(Departure.story(map.loadout).line==4 and map.dialogue.root_display.visible,"saved line restores revealed result")
		if roots.size()==2:
			map.deactivate_location()
			map.queue_free()
			await settle()
			map = await boot("qinglanzong")
			map.activate_location()
			await settle()
			check(Departure.story(map.loadout).active==scene and Departure.story(map.loadout).line==4 and map.dialogue.root_display.visible,"actual disk reload resumes test and result")
		if roots.size() in [2,5]:
			await capture("roots-"+str(roots.size())+"-1920")
			root.size = Vector2i(2560,1440)
			await capture("roots-"+str(roots.size())+"-2560")
			root.size = Vector2i(1920,1080)
		var before: Dictionary = map.loadout.snapshot()
		check(not Departure.command(map.loadout,output+"/missing/fail.json","advance").is_empty() and map.loadout.snapshot()==before,"failed save does not advance")
		while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
		check(map.loadout.growth.roots==roots and "root_test" in Departure.story(map.loadout).done,"test does not reroll or modify roots")
		check(Departure.arrival(map.loadout,SECT,SECT+".point.n30").is_empty(),"test is one shot")
		place(map,SECT+".point.n31")
		check(Departure.arrival(map.loadout,SECT,SECT+".point.n31")=="trial_intro","trial unlocked at right node")
		map.qinglan_departure_controller.try_arrival(SECT+".point.n31")
		check(not map.dialogue.root_display.visible,"root overlay cleared for other scenes")
		while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
		check(Departure.display_entry(map.loadout,{}).stage_id=="trial_preparation" and not map.event_state.is_active(),"preparation ends without fake combat completion")
	# Old suspended route saves remain accepted in both directions and retain line/destination.
	for reverse in [false,true]:
		var old := fixture.duplicate(true)
		old.quests[Departure.ID].done.erase("reunion")
		var q: Dictionary = old.quests[Departure.ID]
		q.active = "reunion"
		q.line = 4
		q.location = {"map_id":SECT,"point_id":SECT+(".point.n03" if reverse else ".point.n01")}
		old.map_location = q.location.duplicate()
		q.route_resume = {"route_id":SECT+".route.r01","from":q.location.point_id,"to":SECT+(".point.n01" if reverse else ".point.n03"),"progress":0.41366863,"destination":SECT+".point.n04","pending_destination":""}
		check(map.loadout.restore(old).is_empty(),"legacy suspended save accepted")
		map.qinglan_departure_controller.route_restored = false
		check(map.qinglan_departure_controller.try_arrival(q.location.point_id),"legacy midroute resumed")
		check(Departure.story(map.loadout).line==4 and map.travel.destination_id==SECT+".point.n04","legacy line and target retained")
		var route: MapRoute = map.content.get_node("Routes/R01_N01_N30")
		check(map.travel.map_position.distance_to(route.curve.sample_baked(route.curve.get_baked_length()*.5))<.1,"legacy resumes at new midpoint")
		while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
	await capture("courtyard-nodes")
	var result := {"checks":checks,"failures":failures,"output":output}
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("QINGLAN_ASSESSMENT "+JSON.stringify(result))
	map.deactivate_location()
	map.queue_free()
	quit(1 if failures else 0)
