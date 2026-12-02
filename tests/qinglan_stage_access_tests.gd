extends "res://tests/qinglan_registration_tests.gd"

func check_stage(map: Control, expected: String) -> void:
	var stage := Departure.access_stage(map.loadout,SECT)
	check(stage.get("until","")==expected,"chapter access stage: " + expected)
	if stage.is_empty(): return
	for point: MapRoutePoint in map.content.get_node("Points").get_children():
		check(point.visible==(point.point_id in stage.points),"only stage nodes visible: " + point.point_id)
	for route: MapRoute in map.content.get_node("Routes").get_children():
		check(route.visible==(route.route_id in stage.routes),"only stage routes visible: " + route.route_id)
	for event: Dictionary in map.event_registry.events.values():
		if event.point_id not in stage.service_points:
			check(not MapEventRegistry.is_unlocked(map.loadout,event),"off-stage service disabled: " + event.id)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-stage-access-20261201/run-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/session.json"
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false,"quick_save":false,"auto_save":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	FileAccess.open(output+"/blocked",FileAccess.WRITE).store_string("save failure fixture")
	var map := await boot("qinglanzong",SECT+".point.n31")
	current_scene = map
	map.activate_location()
	check(Departure.configuration_error().is_empty(),"stage configuration valid")
	# Previously explored nodes cannot bypass the chapter gate.
	var raw: Dictionary = map.loadout.snapshot()
	raw.map_visited[SECT] = map.travel.node_positions.keys()
	check(map.loadout.restore(raw).is_empty(),"all-explored legacy map fixture")
	fixture(map,PRIOR)
	check_stage(map,"registration")
	var path: Array[Dictionary] = map.travel.shortest_path(SECT+".point.n31",HALL)
	check(path.map(func(edge): return edge.id.get_slice(".",5))==["r33","r02","r03","r07"],"only direct trial-to-hall corridor")
	check(not map.travel.request_destination(HOUSE) and not map.travel.request_destination(SECT+".point.n05"),"home and shop cannot be selected before registration")
	await capture("01-before-registration")
	check(MapLoadoutStore.save(map.loadout,save_path).is_empty(),"save gated stage")
	map = await reload_map(map)
	check_stage(map,"registration")
	await walk_to(map,HALL)
	check(Departure.story(map.loadout).active=="registration","walking corridor triggers registration")
	check(map.travel.hidden_points.has(HOUSE),"registration in progress does not unlock house")
	while Departure.story(map.loadout).line<Departure.event("registration",map.loadout).lines.size()-1: map._advance_dialogue()
	finish_failure(map)
	check(map.travel.hidden_points.has(HOUSE),"failed registration save keeps house locked")
	map._advance_dialogue()
	check_stage(map,"residence")
	check(map.travel.current_node_id==HALL and map.travel.mode=="idle","registration does not auto-move")
	target(map,HOUSE)
	await capture("02-house-unlocked")
	await walk_to(map,HOUSE)
	check(Departure.story(map.loadout).active=="residence","house arrival begins settling")
	check(not Departure.access_stage(map.loadout,SECT).is_empty(),"settling dialogue still keeps other regions locked")
	finish_story(map)
	check(Departure.access_stage(map.loadout,SECT).is_empty() and map.travel.hidden_points.is_empty(),"explore-peaks objective releases all chapter node gates")
	check(map.travel.blocked_routes.keys()==[Departure.data.garden_route_id],"all chapter routes open; original escorted garden rule retained")
	check(Departure.display_entry(map.loadout,{}).stage_id=="settled","quest and map unlock together")
	await capture("03-exploration-open")
	# Earlier assessment still needs its entry route and recovery site.
	place(map,SECT+".point.n31")
	fixture(map,PRIOR.filter(func(step): return step not in ["trial_battle","trial_passed"]))
	check_stage(map,"trial_battle")
	check(not map.travel.shortest_path(SECT+".point.n31",Departure.data.trial_rest_location.point_id).is_empty(),"failed assessment can still reach rest")
	check(map.travel.shortest_path(SECT+".point.n31",HALL).is_empty(),"hall remains locked before passing")
	# Older saves outside the corridor retain only their shortest return branch.
	place(map,SECT+".point.n21")
	fixture(map,PRIOR)
	check(not map.travel.shortest_path(SECT+".point.n21",HALL).is_empty(),"legacy distant location has a return path")
	check(not map._try_start_event(SECT+".point.n21","click",true),"legacy return point does not open a peak")
	await walk_to(map,HALL)
	check(map.travel.hidden_points.has(SECT+".point.n21") and map.travel.hidden_points.has(SECT+".point.n08"),"temporary return corridor closes behind player")
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()
	print("QINGLAN_STAGE_ACCESS: %d checks; %d failures; %s" % [checks,failures,output])
	quit(1 if failures else 0)
